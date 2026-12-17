///|
fn assert_reaped(report : @runtime.RunReport) -> Unit raise {
  let started = report.events.filter(fn(event) {
    event.event == "service_started"
  })
  let stopped = report.events.filter(fn(event) {
    event.event == "stopped" && event.service is Some(_)
  })
  assert_eq(
    stopped.map(fn(event) { event.service }),
    started.map(fn(event) { event.service }).rev(),
  )
  assert_false(
    report.events.iter().any(fn(event) { event.event == "cleanup_failed" }),
  )
}

///|
fn with_service(
  config : @harness.Config,
  name : String,
  args : Array[String],
  ready? : @harness.Probe,
) -> @harness.Config {
  {
    ..config,
    services: config.services.map(fn(service) {
      if service.name == name {
        { ..service, args, ready: ready.unwrap_or(service.ready), }
      } else {
        service
      }
    }),
  }
}

///|
// Hold all three listeners until the OS has assigned distinct ports.
async fn fixture_ports() -> (Int32, Int32, Int32) {
  let address = @socket.Addr::parse("127.0.0.1:0")
  let auth = @http.Server(address)
  defer auth.close()
  let storage = @http.Server(address)
  defer storage.close()
  let api = @http.Server(address)
  defer api.close()
  (auth.addr.port(), storage.addr.port(), api.addr.port())
}

///|
async fn verify_cases() -> Unit {
  let program = @env.args()
    .get(1)
    .unwrap_or("_build/native/debug/build/examples/fixture/fixture.exe")
  let (auth_port, storage_port, api_port) = fixture_ports()
  let config = @harness.parse_config(
    @fs.read_file("examples/multi-service/config.json").text(),
  )
  let config = {
    ..config,
    services: config.services.map(fn(service) {
      let (port, args) = match service.name {
        "api" =>
          (
            api_port,
            [
              "api",
              api_port.to_string(),
              auth_port.to_string(),
              storage_port.to_string(),
            ],
          )
        "auth" => (auth_port, ["auth", auth_port.to_string()])
        _ => (storage_port, ["storage", storage_port.to_string()])
      }
      let ready : @harness.Probe = match service.ready {
        Tcp(host, _, timeout) => Tcp(host, port, timeout)
        Http(host, _, path, status, timeout) =>
          Http(host, port, path, status, timeout)
        Alive => Alive
      }
      { ..service, program, args, ready, }
    }),
  }
  let (success, path) = @runtime.run(config, [
    program,
    "smoke",
    api_port.to_string(),
  ])
  guard success.success else { fail(success.to_json().stringify()) }
  assert_eq(success.scenario_exit_code, Some(0))
  assert_reaped(success)
  let raw = @fs.read_file(path).text()
  assert_true(raw.contains("\"success\":true"))
  let ready = success.events.filter(fn(event) { event.event == "service_ready" })
  assert_eq(ready.length(), 3)
  assert_eq(ready[2].service, Some("api"))
  let api_start = success.events
    .iter()
    .find_first(fn(event) {
      event.event == "service_starting" && event.service == Some("api")
    })
    .unwrap()
  assert_true(
    ready[0].sequence < api_start.sequence &&
    ready[1].sequence < api_start.sequence,
  )
  println("PASS successful DAG, HTTP scenario and reverse shutdown")

  let (early, early_path) = @runtime.run(
    with_service(config, "auth", ["fail"]),
    [],
  )
  guard !early.success && early.failure is Some(cause) else {
    fail("expected startup failure")
  }
  assert_eq(cause.service, Some("auth"))
  assert_eq(cause.affected, ["api"])
  assert_true(
    early.events
    .iter()
    .any(fn(event) {
      event.event == "service_blocked" && event.service == Some("api")
    }),
  )
  assert_reaped(early)
  let root = early_path[:early_path.length() - "/report.json".length()].to_owned()
  let snapshot = @json.parse(@fs.read_file(root + "/services.json").text())
  guard snapshot is { "services": Array(services), .. } else {
    fail(snapshot.stringify())
  }
  guard services is [auth, _, api] else { fail(snapshot.stringify()) }
  assert_true(
    auth
    is {
      "name": "auth",
      "status": "failed",
      "failure": { "service": "auth", .. },
      ..
    },
  )
  assert_true(api is { "name": "api", "status": "blocked", .. })
  println("PASS early dependency crash blocks API")

  // Accept no HTTP requests so both timeout cases are independent of local services.
  let silent = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  defer silent.close()
  let timeout = with_service(
    config,
    "storage",
    ["idle"],
    ready=Http("127.0.0.1", silent.addr.port(), "/health", 200, 900),
  )
  let (slow, _) = @runtime.run(timeout, [])
  guard !slow.success && slow.failure is Some(cause) else {
    fail("expected a readiness timeout")
  }
  assert_eq(cause.phase, "readiness")
  assert_eq(cause.service, Some("storage"))
  assert_reaped(slow)
  println("PASS probe timeout rolls back started services")

  let (crashed, _) = @runtime.run(
    with_service(config, "storage", ["crash", storage_port.to_string()]),
    [program, "idle"],
  )
  guard !crashed.success && crashed.failure is Some(cause) else {
    fail("expected a running service crash")
  }
  assert_eq(cause.phase, "scenario")
  assert_eq(cause.service, Some("storage"))
  assert_true(cause.exit_code is Some(code) && code != 0)
  assert_reaped(crashed)
  println("PASS running dependency crash stops scenario and other services")

  for budget in [5, 10, 25] {
    let one = {
      ..config.services[0],
      name: "one",
      depends_on: [],
      args: ["idle"],
      ready: Alive,
    }
    let limited : @harness.Config = {
      services: [one],
      limits: { ..config.limits, startup_timeout_ms: budget, },
    }
    let (brief, _) = @runtime.run(limited, [])
    let ready = brief.events.any(event => event.event == "service_ready")
    assert_eq(ready, brief.success)
    if brief.failure is Some(failure) {
      assert_eq(failure.phase, "startup")
      assert_eq(failure.service, Some("one"))
    }
  }
  println("PASS short budgets never contradict a ready event")
  let deadline = @harness.parse_config(
    (
      #|{"version":1,"limits":{"max_parallel":1,"startup_timeout_ms":1200},"services":[
      #|{"name":"auth","program":"x","args":["idle"]},
      #|{"name":"queued","program":"x","args":["idle"]},
      #|{"name":"api","program":"x","depends_on":["auth"]},
      #|{"name":"ui","program":"x","depends_on":["api"]}]}
    ),
  )
  let deadline = with_service(
    deadline,
    "auth",
    ["idle"],
    ready=Http("127.0.0.1", silent.addr.port(), "/health", 200, 5000),
  )
  let (expired, report_path) = @runtime.run(
    {
      ..deadline,
      services: deadline.services.map(service => { ..service, program, }),
    },
    [],
  )
  guard expired.failure is Some(cause) else { fail("expected global timeout") }
  assert_eq(cause.phase, "startup")
  assert_eq(cause.service, Some("auth"))
  assert_eq(cause.affected, ["api", "ui"])
  let folder = report_path[:report_path.length() - "/report.json".length()].to_owned()
  let states = @json.parse(@fs.read_file(folder + "/services.json").text())
  assert_true(
    states
    is {
      "services": [
        { "status": "timed_out", .. },
        { "status": "not_started", .. },
        { "status": "blocked", .. },
        { "status": "blocked", .. },
      ],
      ..
    },
  )
  assert_false(@fs.exists(folder + "/fixture"))
  println(
    "PASS global deadline records blocked descendants and preserves queued services",
  )
}

///|
async fn main {
  @async.with_timeout(45000, verify_cases)
}
