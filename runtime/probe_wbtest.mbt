///|
async test "automatic readiness shares deadline and rejects malformed ports" {
  let root = @fs.tmpdir(prefix="mh-port-")
  defer @fs.rmdir(root, recursive=true)
  let file = root + "/port"
  let trace = new_trace()
  assert_false(wait_ready(Tcp("127.0.0.1", 0, 50), file~, trace~))
  assert_eq(
    trace.fields.get("last_error"),
    Some(Json("waiting for service port")),
  )
  @fs.write_file(file, "65536")
  assert_false(wait_ready(Tcp("127.0.0.1", 0, 500), file~, trace~))
  assert_eq(trace.fields.get("last_error"), Some(Json("invalid port file")))
  assert_eq(trace.attempts, 0)
}

///|
test "probe completion uses an inclusive deadline independent of polling" {
  assert_true(within_startup_budget(99L, 100L))
  assert_true(within_startup_budget(100L, 100L))
  assert_false(within_startup_budget(101L, 100L))
}

///|
async fn exercise_http(host : String, server : @http.Server) -> Unit {
  let port = server.addr.port()
  let calls = Ref(0)
  @async.with_task_group(async fn(group) {
    group.spawn_bg(no_wait=true, () => {
      server.run_forever(allow_failure=true, async fn(request, _, conn) {
        let code = match request.path {
          "/fast" => {
            @async.sleep(150)
            200
          }
          "/slow" => {
            @async.sleep(700)
            200
          }
          "/retry" => {
            calls.val += 1
            if calls.val == 1 {
              503
            } else {
              200
            }
          }
          "/hang" => {
            calls.val += 1
            if calls.val == 1 {
              @async.sleep(5000)
            }
            200
          }
          "/never" => 503
          _ => 200
        }
        conn.send_response(code, "test")
        conn.end_response()
      })
    })
    assert_true(wait_ready(Tcp(host, port, 1500)))
    assert_true(wait_ready(Http(host, port, "/", 200, 1500)))
    if host == "127.0.0.1" {
      for path in ["/fast", "/slow", "/retry"] {
        assert_true(wait_ready(Http(host, port, path, 200, 2500)))
      }
      assert_true(calls.val >= 2)
      calls.val = 0
      assert_true(wait_ready(Http(host, port, "/hang", 200, 1200)))
      assert_true(calls.val >= 2)
      let trace = new_trace()
      assert_false(wait_ready(Http(host, port, "/never", 200, 300), trace~))
      assert_true(trace.attempts > 1)
      assert_eq(trace.fields.get("actual_status"), Some(Json(503)))
      assert_eq(trace.fields.get("expected_status"), Some(Json(200)))
    }
  })
}

///|
async test "IPv4 TCP, slow HTTP, status changes, stalled and never ready" {
  let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  defer server.close()
  @async.with_timeout(10000, () => exercise_http("127.0.0.1", server))
}

///|
async test "loopback capability check and IPv6 TCP and HTTP when available" {
  let server = @http.Server(@socket.Addr::parse("[::1]:0")) catch {
    error => {
      if @env.get_env_var("MOONHARNESS_REQUIRE_IPV6") != Some("1") {
        println("SKIP IPv6 loopback bind unavailable: \{error}")
        return
      }
      fail("IPv6 listener unavailable: \{error}")
    }
  }
  defer server.close()
  @async.with_timeout(5000, () => exercise_http("::1", server))
}
