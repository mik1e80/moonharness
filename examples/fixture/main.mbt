///|
async fn reply(
  connection : @http.ServerConnection,
  code : Int32,
  reason : String,
  body : String,
) -> Unit {
  connection.send_response(code, reason)
  connection.write(body)
  connection.end_response()
}

///|
async fn fetch(port : Int32, path : String) -> String {
  let (response, body) = @http.get("http://127.0.0.1:\{port}\{path}")
  guard response.code == 200 else {
    fail("upstream HTTP status \{response.code}")
  }
  body.text()
}

///|
async fn serve(
  role : String,
  port : Int32,
  publish? : String,
  auth~ : Int32 = 18081,
  storage~ : Int32 = 18082,
) -> Unit {
  let server = @http.Server(
    @socket.Addr::parse("127.0.0.1:\{port}"),
    reuse_addr=port != 0,
  )
  defer server.close()
  if publish is Some(directory) {
    let file = directory + "/" + role + ".port"
    @fs.write_file(
      file + ".tmp",
      server.addr.port().to_string(),
      create_mode=CreateNew,
    )
    @fs.rename(file + ".tmp", file)
  }
  println("\{role} listening on \{server.addr.port()}")
  server.run_forever(allow_failure=true, async fn(request, _, connection) {
    match (role, request.path) {
      (_, "/health") => reply(connection, 200, "OK", "ready")
      ("auth", "/identity") => reply(connection, 200, "OK", "demo-user")
      ("storage", "/item") => reply(connection, 200, "OK", "integration-record")
      ("api", "/summary") => {
        let identity = fetch(auth, "/identity")
        let item = fetch(storage, "/item")
        reply(connection, 200, "OK", "\{identity}:\{item}")
      }
      _ => reply(connection, 404, "Not Found", "")
    }
  })
}

///|
async fn published_port(directory : String, role : String) -> Int32 {
  @string.parse_int(@fs.read_file(directory + "/" + role + ".port").text())
}

///|
async fn main {
  match @env.args()[1:] {
    ["dynamic", "api", directory] =>
      serve(
        "api",
        0,
        publish=directory,
        auth=published_port(directory, "auth"),
        storage=published_port(directory, "storage"),
      )
    ["dynamic", "crash", directory] =>
      @async.with_task_group(async fn(group) {
        group.spawn_bg(
          () => serve("storage", 0, publish=directory),
          no_wait=true,
        )
        @async.sleep(3000)
        fail("intentional running fixture crash")
      })
    ["dynamic", role, directory] => serve(role, 0, publish=directory)
    ["api", port, auth, storage] =>
      serve(
        "api",
        @string.parse_int(port),
        auth=@string.parse_int(auth),
        storage=@string.parse_int(storage),
      )
    ["smoke", .. ports] => {
      let port = match ports {
        [] => 18080
        ["dynamic", directory] => published_port(directory, "api")
        [value] => @string.parse_int(value)
        _ => fail("expected at most one API port")
      }
      let actual = fetch(port, "/summary")
      guard actual == "demo-user:integration-record" else {
        fail("incorrect API response: \{actual}")
      }
      println(actual)
    }
    ["echo", value] => println(value)
    ["large-log"] => println("x".repeat(1_049_000))
    ["write-fixture", value] => {
      guard @env.get_env_var("MOONHARNESS_FIXTURE_DIR") is Some(directory) else {
        fail("missing fixture directory")
      }
      @fs.write_file(directory + "/input.txt", value)
      println(value)
    }
    ["fail"] => fail("intentional fixture failure")
    ["tree", mode, marker] => {
      // Bypass the fixture runtime's own automatic child cancellation.
      let pid = @process.spawn_orphan(@env.args()[0], ["idle"])
      @fs.write_file(marker + ".tmp", pid.to_string())
      @fs.rename(marker + ".tmp", marker)
      if mode == "crash" {
        @async.sleep(300)
        fail("intentional parent crash")
      }
      @async.sleep(30000)
    }
    ["mark-cwd"] => {
      @fs.write_file("started", "ready", create_mode=CreateNew)
      @async.sleep(30000)
    }
    ["await-markers", first, second] =>
      @async.with_timeout(5000, async fn() {
        while !@fs.exists(first) || !@fs.exists(second) {
          @async.sleep(10)
        }
      })
    ["idle"] => @async.sleep(30000)
    ["crash", port] =>
      @async.with_task_group(async fn(group) {
        group.spawn_bg(
          () => serve("storage", @string.parse_int(port)),
          no_wait=true,
        )
        @async.sleep(3000)
        fail("intentional running fixture crash")
      })
    [role, port] => serve(role, @string.parse_int(port))
    _ => fail("expected a service role and port, or a fixture command")
  }
}
