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
    for ;; {
      let ok = @async.with_timeout_opt(500, () => probe_once(probe)) catch {
        _ => None
      }
      if ok == Some(true) {
        break true
      }
      @async.sleep(25)
    }
  })
  result.unwrap_or(false)
}
