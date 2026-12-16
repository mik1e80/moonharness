///|
fn authority(host : String, port : Int32) -> String {
  if host == "::1" {
    "[::1]:\{port}"
  } else {
    "\{host}:\{port}"
  }
}

///|
async fn probe_once(probe : @harness.Probe) -> Bool {
  match probe {
    Alive => true
    Tcp(host, port, _) => {
      let connection = @socket.Tcp::connect(
        @socket.Addr::parse(authority(host, port)),
      )
      connection.close()
      true
    }
    Http("::1", port, route, status, _) => ipv6_http(port, route, status)
    Http(host, port, route, status, _) => {
      let (response, client) = @http.get_stream(
        "http://\{authority(host, port)}\{route}",
      )
      client.close()
      response.code == status
    }
  }
}

///|
async fn wait_ready(probe : @harness.Probe) -> Bool {
  let timeout = match probe {
    Alive => return true
    Tcp(_, _, timeout) | Http(_, _, _, _, timeout) => timeout
  }
  let result = @async.with_timeout_opt(timeout, async fn() {
    @async.with_task_group(async fn(group) {
      let done : @async.Queue[Unit] = @async.Queue(kind=DiscardOldest(1))
      group.spawn_bg(no_wait=true, async fn() {
        retry_probe(probe)
        ignore(done.try_put(()))
      })
      // A stalled request must not monopolize the entire budget.
      if probe is Http(_, _, _, _, _) {
        group.spawn_bg(no_wait=true, async fn() {
          @async.sleep((timeout / 2).max(1))
          retry_probe(probe)
          ignore(done.try_put(()))
        })
      }
      done.get()
    })
  })
  result is Some(_)
}

///|
async fn retry_probe(probe : @harness.Probe) -> Unit {
  for ;; {
    let ok = probe_once(probe) catch {
      error => if @async.is_being_cancelled() { raise error } else { false }
    }
    if ok {
      break
    }
    @async.sleep(25)
  }
}

///|
/// Connect the numeric address directly. Only the HTTP Host field needs brackets.
async fn ipv6_http(port : Int32, route : String, status : Int32) -> Bool {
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
