///|
fn assert_reaped(
  config : @harness.Config,
  report : @runtime.RunReport,
) -> Unit raise {
  let started = report.events.filter(fn(event) {
    event.event == "service_started"
  })
  let stopped = report.events.filter(fn(event) {
    event.event == "stopped" && event.service is Some(_)
  })
  let started_names = started.filter_map(fn(event) { event.service })
  let expected = config
    .validate()
    .shutdown_order()
    .filter(name => started_names.contains(name))
  assert_eq(stopped.filter_map(fn(event) { event.service }), expected)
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
async fn verify_cases() -> Unit {
  let program = @env.args()
    .get(1)
    .unwrap_or("_build/native/debug/build/examples/fixture/fixture.exe")
  let config = @harness.parse_config(
    @fs.read_file("examples/multi-service/config.json").text(),
  )
  let config = {
    ..config,
    services: config.services.map(fn(service) {
      {
        ..service,
        program,
        args: [service.name, "0"],
        ready: HttpSession("127.0.0.1", 0, "/health", 200, 5000),
      }
    }),
  }
  let (success, path) = @async.with_task_group(async fn(group) {
    let first = group.spawn(() => @runtime.run(config, [program, "smoke"]))
    let (second, second_path) = @runtime.run(config, [program, "smoke"])
    guard second.success else { fail(second.to_json().stringify()) }
    let (first_report, first_path) = first.wait()
    assert_true(first_path != second_path)
    assert_true(first_report.run_id != second.run_id)
    assert_reaped(config, second)
    (first_report, first_path)
  })
  guard success.success else { fail(success.to_json().stringify()) }
  assert_eq(success.scenario_exit_code, Some(0))
  assert_reaped(config, success)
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
  println(
    "PASS concurrent DAG sessions with kernel-assigned ports and reverse shutdown",
  )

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
      event.event == "service_blocked" &&
      event.service == Some("api") &&
      event.detail == Some("auth -> api")
    }),
  )
  assert_reaped(config, early)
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

  let timeout = with_service(
    config,
    "storage",
    ["idle"],
    ready=HttpSession("127.0.0.1", 0, "/health", 200, 900),
  )
  let (slow, _) = @runtime.run(timeout, [])
  guard !slow.success && slow.failure is Some(cause) else {
    fail("expected a readiness timeout")
  }
  assert_eq(cause.phase, "readiness")
  assert_eq(cause.service, Some("storage"))
  assert_true(
    slow.to_json()
    is {
      "readiness_diagnostics": [
        {
          "service": "storage",
          "code": "readiness_timeout",
          "attempts": Number(attempts, ..),
          ..
        },
      ],
      ..
    } &&
    attempts > 0.0,
  )
  assert_reaped(config, slow)
  println("PASS probe timeout rolls back started services")

  let (crashed, _) = @runtime.run(
    with_service(config, "storage", ["crash", "0"]),
    [program, "idle"],
  )
  guard !crashed.success && crashed.failure is Some(cause) else {
    fail("expected a running service crash")
  }
  assert_eq(cause.phase, "scenario")
  assert_eq(cause.service, Some("storage"))
  assert_true(cause.exit_code is Some(code) && code != 0)
  assert_reaped(config, crashed)
  println("PASS running dependency crash stops scenario and other services")

  let deadline = @harness.parse_config(
    (
      #|{"version":1,"limits":{"max_parallel":1,"startup_timeout_ms":1200},"services":[
      #|{"name":"auth","program":"x","args":["idle"],"ready":{"kind":"tcp","port":1,"timeout_ms":5000}},
      #|{"name":"queued","program":"x","args":["idle"]},
      #|{"name":"api","program":"x","depends_on":["auth"]},
      #|{"name":"ui","program":"x","depends_on":["api"]}]}
    ),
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
