///|
async test "a listening readiness endpoint is rejected before service startup" {
  let listener = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
  defer listener.close()
  let config = @harness.parse_config(
    "{\"version\":1,\"services\":[{\"name\":\"worker\",\"program\":\"unused\"}]}",
  )
  let service = {
    ..config.services[0],
    ready: Tcp("127.0.0.1", listener.addr.port(), 500),
  }
  let (report, _) = run({ ..config, services: [service], }, [])
  guard report.failure is Some(failure) else {
    fail("missing preflight failure")
  }
  assert_eq(failure.phase, "preflight")
  assert_eq(failure.service, Some("worker"))
  assert_false(
    report.events.iter().any(event => event.event == "service_started"),
  )
}

///|
test "report retains the execution failure alongside cleanup and artifact errors" {
  let events = []
  record(events, "cleanup_failed", service="worker", detail="stop failed")
  record(events, "log_capture", service="worker", detail="write_error")
  let report : RunReport = {
    version: 1,
    run_id: "test",
    success: false,
    events,
    failure: Some(session_failure("scenario", "scenario failed")),
    scenario_exit_code: None,
  }
  let json = report.to_json()
  assert_true(
    json
    is {
      "execution_success": false,
      "cleanup_success": false,
      "failure": { "phase": "scenario", .. },
      ..
    },
  )
  guard json
    is {
      "cleanup_errors": Array(cleanup),
      "artifact_errors": Array(artifacts),
      ..
    } else {
    fail("missing error summaries")
  }
  assert_eq(cleanup.length(), 1)
  assert_eq(artifacts.length(), 1)
}

///|
async test "embedded readiness callbacks retry with the current run ID" {
  let attempts = Ref(0)
  let check : ReadinessCheck = async fn(run_id) {
    @async.pause()
    assert_eq(run_id, "callback-session")
    attempts.val += 1
    if attempts.val == 1 {
      fail("fixture not ready yet")
    }
  }
  assert_true(wait_ready(Alive, "callback-session", check~) is Ok(_))
  assert_eq(attempts.val, 2)
}

///|
async test "HTTP readiness can require the current run ID" {
  let key = @http.CaseInsensitiveString("x-moonharness-run-id")
  let server = @http.Server(
    @socket.Addr::parse("127.0.0.1:0"),
    headers=Map([(key, "expected-session")]),
  )
  defer server.close()
  let probe : @harness.Probe = HttpSession(
    "127.0.0.1",
    server.addr.port(),
    "/",
    200,
    1000,
  )
  @async.with_task_group(async fn(group) {
    group.spawn_bg(no_wait=true, () => {
      server.run_forever(async fn(_, _, conn) {
        conn.send_response(200, "OK")
        conn.end_response()
      })
    })
    assert_true(probe_once(probe, "expected-session") is None)
    assert_eq(
      probe_once(probe, "different-session").map(issue => issue.message),
      Some("HTTP readiness response did not match the run ID"),
    )
  })
}
