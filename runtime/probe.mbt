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
priv struct ProbeIssue {
  kind : String
  message : String
  status : Int32?
}

///|
priv struct ReadinessFailure {
  attempts : Int32
  last : ProbeIssue
}

///|
fn probe_issue(kind : String, message : String, status? : Int32) -> ProbeIssue {
  { kind, message, status, }
}

///|
fn ReadinessFailure::message(self : ReadinessFailure) -> String {
  "readiness deadline exceeded after \{self.attempts} attempt(s); last result: \{self.last.message}"
}

///|
fn ReadinessFailure::diagnostic(
  self : ReadinessFailure,
  service : String,
) -> Json {
  let fields = Map([
    ("service", Json(service)),
    ("code", Json("readiness_timeout")),
    ("attempts", Json(self.attempts)),
    ("last_code", Json(self.last.kind)),
    ("last_error", Json(self.last.message)),
  ])
  json_optional(fields, "last_http_status", self.last.status)
  Json::object(fields)
}

///|
async fn probe_once(probe : @harness.Probe, run_id : String) -> ProbeIssue? {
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
        Some(
          probe_issue(
            "unexpected_http_status",
            "HTTP status \{response.code}, expected \{status}",
            status=response.code,
          ),
        )
      } else if probe is HttpSession(_, _, _, _, _) &&
        response.headers.get(
          @http.CaseInsensitiveString("X-MoonHarness-Run-Id"),
        ) !=
        Some(run_id) {
        Some(
          probe_issue(
            "run_identity_mismatch",
            "HTTP readiness response did not match the run ID",
            status=response.code,
          ),
        )
      } else {
        None
      }
    }
  }
}

///|
/// A trusted readiness callback receives the current run ID. It returns once\n/// ready and raises to request a retry until the readiness deadline expires.
pub type ReadinessCheck = async (String) -> Unit

///|
async fn wait_ready(
  probe : @harness.Probe,
  run_id : String,
  port_file? : String,
  check? : ReadinessCheck,
) -> Result[Unit, ReadinessFailure] {
  let timeout = match probe {
    Alive if check is None => return Ok(())
    Alive => 10000
    Tcp(_, _, timeout)
    | Http(_, _, _, _, timeout)
    | HttpSession(_, _, _, _, timeout) => timeout
  }
  let mut attempts = 0
  let mut last = probe_issue("attempt_timeout", "probe did not finish")
  let mut last_status : Int32? = None
  let done = @async.with_timeout_opt(timeout, async fn() {
    for ;; {
      attempts += 1
      let result = @async.with_timeout_opt(500, async fn() {
        if check is Some(callback) {
          callback(run_id)
          return None
        }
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
        @os_error.OSError(_, ..) as error if error.is_ECONNREFUSED() =>
          Some(Some(probe_issue("connection_refused", "\{error}")))
        @http.BadRequest
        | @http.HttpVersionNotSupported(_)
        | @http.NotImplemented as error =>
          Some(Some(probe_issue("invalid_http_response", "\{error}")))
        error => Some(Some(probe_issue("probe_error", "\{error}")))
      }
      match result {
        Some(None) => break
        Some(Some(issue)) => {
          last = issue
          if issue.status is Some(_) {
            last_status = issue.status
          }
        }
        None => last = probe_issue("attempt_timeout", "probe attempt timed out")
      }
      @async.sleep(25)
    }
  })
  if done is Some(_) {
    Ok(())
  } else {
    Err({ attempts, last: { ..last, status: last_status, }, })
  }
}
