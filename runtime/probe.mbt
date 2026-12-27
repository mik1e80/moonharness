///|
fn authority(host : String, port : Int32) -> String {
  if host == "::1" {
    "[::1]:\{port}"
  } else {
    "\{host}:\{port}"
  }
}

///|
priv struct Trace {
  mut attempts : Int32
  fields : Map[String, Json]
}

///|
fn new_trace() -> Trace {
  { attempts: 0, fields: {}, }
}

///|
async fn probe_once(probe : @harness.Probe, trace : Trace) -> Bool {
  match probe {
    Alive => true
    Tcp(host, port, _) => {
      let connection = @socket.Tcp::connect(
        @socket.Addr::parse(authority(host, port)),
      )
      connection.close()
      true
    }
    Http("::1", port, route, status, _) => ipv6_http(port, route, status, trace)
    Http(host, port, route, status, _) => {
      let (response, client) = @http.get_stream(
        "http://\{authority(host, port)}\{route}",
      )
      client.close()
      trace.fields["actual_status"] = Json(response.code)
      response.code == status
    }
  }
}

///|
async fn wait_ready(
  probe : @harness.Probe,
  trace~ : Trace = new_trace(),
  file~ : String = "",
) -> Bool {
  let start = @async.now()
  defer trace.fields.set("elapsed_ms", Json((@async.now() - start).to_int()))
  match probe {
    Alive => return true
    Tcp(h, p, _) => {
      trace.fields["kind"] = "tcp"
      trace.fields["endpoint"] = Json(authority(h, p))
    }
    Http(h, p, path, status, _) => {
      trace.fields["kind"] = "http"
      trace.fields["endpoint"] = Json(authority(h, p) + path)
      trace.fields["expected_status"] = Json(status)
    }
  }
  let timeout = match probe {
    Alive => return true
    Tcp(_, _, timeout) | Http(_, _, _, _, timeout) => timeout
  }
  let result = @async.with_timeout_opt(timeout, async fn() {
    let probe : @harness.Probe = match probe {
      Tcp(h, 0, t) => Tcp(h, published_port(file, trace), t)
      Http(h, 0, path, status, t) =>
        Http(h, published_port(file, trace), path, status, t)
      _ => probe
    }
    match probe {
      Tcp(_, 0, _) | Http(_, 0, _, _, _) => return false
      Tcp(h, p, _) => {
        trace.fields["port"] = Json(p)
        trace.fields["endpoint"] = Json(authority(h, p))
      }
      Http(h, p, path, _, _) => {
        trace.fields["port"] = Json(p)
        trace.fields["endpoint"] = Json(authority(h, p) + path)
      }
      Alive => ()
    }
    @async.with_task_group(async fn(group) {
      let done : @async.Queue[Unit] = @async.Queue(kind=DiscardOldest(1))
      group.spawn_bg(no_wait=true, async fn() {
        retry_probe(probe, trace)
        ignore(done.try_put(()))
      })
      // A stalled request must not monopolize the entire budget.
      if probe is Http(_, _, _, _, _) {
        group.spawn_bg(no_wait=true, async fn() {
          @async.sleep((timeout / 2).max(1))
          retry_probe(probe, trace)
          ignore(done.try_put(()))
        })
      }
      done.get()
    })
    true
  })
  result is Some(true)
}

///|
async fn retry_probe(probe : @harness.Probe, trace : Trace) -> Unit {
  for ;; {
    trace.attempts += 1
    trace.fields["attempts"] = Json(trace.attempts)
    let attempt = new_trace()
    if !trace.fields.contains("last_error") {
      trace.fields["last_error"] = "request timed out"
    }
    let ok = try {
      let passed = probe_once(probe, attempt)
      trace.fields.remove("actual_status")
      if passed {
        trace.fields.remove("last_error")
      } else if attempt.fields.get("actual_status") is Some(code) {
        trace.fields["actual_status"] = code
        trace.fields["last_error"] = "unexpected HTTP status"
      } else {
        trace.fields["last_error"] = "invalid HTTP response"
      }
      passed
    } catch {
      error => {
        if @async.is_being_cancelled() {
          raise error
        }
        trace.fields.remove("actual_status")
        trace.fields["last_error"] = Json("\{error}")
        false
      }
    }
    if ok {
      break
    }
    @async.sleep(25)
  }
}

///|
/// Connect the numeric address directly. Only the HTTP Host field needs brackets.
async fn ipv6_http(
  port : Int32,
  route : String,
  status : Int32,
  trace : Trace,
) -> Bool {
  let host = authority("::1", port)
  let conn = @socket.Tcp::connect(@socket.Addr::parse(host))
  defer conn.close()
  @io.Writer::write(
    conn,
    "GET \{route} HTTP/1.1\r\nHost: \{host}\r\nConnection: close\r\n\r\n",
  )
  let expected = status.to_string()
  let head = @buffer.Buffer()
  let mut matched = 0
  while head.length() < 65536 {
    guard @io.Reader::read_some(conn, max_len=4096) is Some(chunk) else {
      return false
    }
    for byte in chunk {
      head.write_byte(byte)
      if head.length() > 65536 {
        return false
      }
      if byte == b"\r\n\r\n"[matched] {
        matched += 1
        if matched == 4 {
          let line = @utf8.decode_lossy(head.to_bytes())
            .split("\r\n")
            .to_array()[0]
          let parts = line.split(" ").to_array()
          if parts.length() >= 2 {
            let code = @string.parse_int(parts[1]) catch { _ => return false }
            trace.fields["actual_status"] = Json(code)
          }
          return parts.length() >= 2 &&
            (parts[0] == "HTTP/1.1" || parts[0] == "HTTP/1.0") &&
            parts[1].to_owned() == expected
        }
      } else {
        matched = if byte == b'\r' { 1 } else { 0 }
      }
    }
  }
  false
}
