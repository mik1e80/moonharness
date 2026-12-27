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
// A stable health endpoint bridges the fixed configuration and the port
// actually bound by the fixture. No listener is closed and rebound.
async fn health_bridge(
  server : @http.Server,
  file : String,
  probe : @harness.Probe,
) -> Unit {
  server.run_forever(allow_failure=true, async fn(_, _, connection) {
    let ready = try {
      let port = @string.parse_int(@fs.read_file(file).text())
      match probe {
        Tcp(_, _, _) => {
          let socket = @socket.Tcp::connect(
            @socket.Addr::parse("127.0.0.1:\{port}"),
          )
          socket.close()
          true
        }
        Http(_, _, path, status, _) => {
          let (response, _) = @http.get("http://127.0.0.1:\{port}\{path}")
          response.code == status
        }
        Alive => false
      }
    } catch {
      error => if @async.is_being_cancelled() { raise error } else { false }
    }
    connection.send_response(if ready { 200 } else { 503 }, "probe")
    connection.end_response()
  })
}

///|
async fn run_fixture(
  config : @harness.Config,
  scenario : Array[String],
) -> (@runtime.RunReport, String) {
  let directory = @fs.tmpdir(prefix="mh-ports-")
  defer @fs.rmdir(directory, recursive=true)
  let bridges : Array[@http.Server] = []
  defer (for server in bridges {
    server.close()
  })
  @async.with_task_group(async fn(group) {
    let services = []
    for service in config.services {
      if service.args is ["idle"] {
        services.push(service)
        continue
      }
      let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
      bridges.push(server)
      let file = directory + "/" + service.name + ".port"
      group.spawn_bg(
        () => health_bridge(server, file, service.ready),
        no_wait=true,
      )
      let args = match service.args {
        ["fail"] => ["fail"]
        ["crash"] => ["dynamic", "crash", directory]
        _ => ["dynamic", service.name, directory]
      }
      let timeout = match service.ready {
        Tcp(_, _, t) | Http(_, _, _, _, t) => t
        Alive => fail("expected network probe")
      }
      services.push({
        ..service,
        args,
        ready: Http("127.0.0.1", server.addr.port(), "/health", 200, timeout),
      })
    }
    let command = if scenario is [_, "smoke"] {
      [..scenario, "dynamic", directory]
    } else {
      scenario
    }
    @runtime.run({ ..config, services, }, command)
  })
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
    services: config.services.map(service => { ..service, program, }),
  }
  let (success, path) = run_fixture(config, [program, "smoke"])
  guard success.success else { fail(success.to_json().stringify()) }
  assert_eq(success.scenario_exit_code, Some(0))
  assert_true(
    success.scenario
    is {
      "status": "passed",
      "logs": {
        "stdout": { "drained": true, .. },
        "stderr": { "discarded_bytes": 0, .. },
        ..
      },
      ..
    },
  )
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
  let automatic = @harness.parse_config(
    @fs.read_file("examples/auto.json").text(),
  )
  let (dynamic, _) = @runtime.run(
    { ..automatic, services: automatic.services.map(s => { ..s, program, }), },
    [program, "smoke", "auto"],
  )
  guard dynamic.success else { fail(dynamic.to_json().stringify()) }
  println("PASS dynamic TCP and HTTP dependency and scenario ports")
  let basic = @harness.parse_config(
    @fs.read_file("examples/basic/config.json").text(),
  )
  let basic = { ..basic, services: basic.services.map(s => { ..s, program, }), }
  let (large, _) = @runtime.run(basic, [program, "large-log"])
  assert_true(
    large.scenario
    is {
      "logs": {
        "stdout": {
          "written_bytes": 1048576,
          "truncated": true,
          "discarded_bytes": Number(n, ..),
          ..
        },
        "stderr": { "truncated": false, .. },
        ..
      },
      ..
    } &&
    n > 0,
  )
  let (expired, _) = @runtime.run(
    { ..basic, limits: { ..basic.limits, scenario_timeout_ms: 300, }, },
    [program, "idle"],
  )
  assert_true(
    expired.scenario is { "status": "timed_out", "exit_code": Null, .. },
  )
  let (failed, _) = @runtime.run(basic, [program, "fail"])
  assert_true(
    failed.scenario is { "status": "failed", "exit_code": Number(code, ..), .. } &&
    code != 0,
  )
  println("PASS independent log limits, scenario timeout and nonzero exit")

  let (early, early_path) = run_fixture(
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
  let (slow, _) = run_fixture(timeout, [])
  guard !slow.success && slow.failure is Some(cause) else {
    fail("expected a readiness timeout")
  }
  assert_eq(cause.phase, "readiness")
  assert_eq(cause.service, Some("storage"))
  assert_reaped(slow)
  println("PASS probe timeout rolls back started services")

  let (crashed, _) = run_fixture(with_service(config, "storage", ["crash"]), [
    program, "idle",
  ])
  guard !crashed.success && crashed.failure is Some(cause) else {
    fail("expected a running service crash")
  }
  assert_eq(cause.phase, "scenario")
  assert_eq(cause.service, Some("storage"))
  assert_true(cause.exit_code is Some(code) && code != 0)
  assert_reaped(crashed)
  assert_true(
    crashed.scenario
    is {
      "status": "cancelled",
      "reason": "dependency_crashed",
      "service": "storage",
      "stdout_log": "scenario.stdout.log",
      ..
    },
  )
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
    if ready != brief.success {
      fail(brief.to_json().stringify())
    }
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
