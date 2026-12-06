///|
fn authority(host : String, port : Int32) -> String {
  if host == "::1" {
    "[::1]:\{port}"
  } else {
    "\{host}:\{port}"
  }
}

///|
async fn connect_to_endpoint(host : String, port : Int32) -> Unit {
  let connection = @socket.Tcp::connect(
    @socket.Addr::parse(authority(host, port)),
  )
  connection.close()
}

///|
/// Refuse an already listening endpoint before spawning its configured service.
async fn occupied_endpoint(probe : @harness.Probe, budget : Int32) -> String? {
  let (host, port) = match probe {
    Alive => return None
    Tcp(host, port, _)
    | Http(host, port, _, _, _)
    | HttpSession(host, port, _, _, _) => (host, port)
  }
  guard port > 0 else { return None }
  let connected = @async.with_timeout_opt(budget.min(200), () => {
    connect_to_endpoint(host, port)
  }) catch {
    _ => None
  }
  connected.map(fn(_) { authority(host, port) })
}

///|
async fn probe_once(probe : @harness.Probe, run_id : String) -> String? {
  match probe {
    Alive => None
    Tcp(host, port, _) => {
      connect_to_endpoint(host, port)
      None
    }
    Http(host, port, route, status, _)
    | HttpSession(host, port, route, status, _) => {
      let (response, client) = @http.get_stream(
        "http://\{authority(host, port)}\{route}",
      )
      client.close()
      if response.code != status {
        Some("HTTP status \{response.code}, expected \{status}")
      } else if probe is HttpSession(_, _, _, _, _) &&
        response.headers.get(
          @http.CaseInsensitiveString("X-MoonHarness-Run-Id"),
        ) !=
        Some(run_id) {
        Some("HTTP readiness response did not match the run ID")
      } else {
        None
      }
    }
  }
}

///|
async fn wait_ready(
  probe : @harness.Probe,
  run_id : String,
  port_file? : String,
) -> Result[Unit, String] {
  let timeout = match probe {
    Alive => return Ok(())
    Tcp(_, _, timeout)
    | Http(_, _, _, _, timeout)
    | HttpSession(_, _, _, _, timeout) => timeout
  }
  let mut attempts = 0
  let mut last = "probe did not finish"
  let done = @async.with_timeout_opt(timeout, async fn() {
    for ;; {
      attempts += 1
      let result = @async.with_timeout_opt(500, async fn() {
        let endpoint : @harness.Probe = match probe {
          HttpSession(host, 0, route, status, timeout) => {
            guard port_file is Some(path) else {
              fail("missing readiness port file path")
            }
            HttpSession(host, read_ready_port(path), route, status, timeout)
          }
          _ => probe
        }
        probe_once(endpoint, run_id)
      }) catch {
        error => Some(Some("\{error}"))
      }
      match result {
        Some(None) => break
        Some(Some(reason)) => last = reason
        None => last = "probe attempt timed out"
      }
      @async.sleep(25)
    }
  })
  if done is Some(_) {
    Ok(())
  } else {
    Err(
      "readiness deadline exceeded after \{attempts} attempt(s); last result: \{last}",
    )
  }
}
