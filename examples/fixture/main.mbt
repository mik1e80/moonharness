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
async fn published_port(service : String, fallback : Int32) -> Int32 {
  guard @env.get_env_var("MOONHARNESS_FIXTURE_DIR") is Some(directory) else {
    return fallback
  }
  let path = "\{directory}/\{service}.port"
  let exists = Some(@fs.kind(path, follow_symlink=false)) catch { _ => None }
  if exists is Some(Regular) {
    @string.parse_int(@fs.read_file(path).text())
  } else {
    fallback
  }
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
async fn serve(role : String, port : Int32) -> Unit {
  let headers : Map[@http.CaseInsensitiveString, String] = Map([])
  if @env.get_env_var("MOONHARNESS_RUN_ID") is Some(run_id) {
    headers[@http.CaseInsensitiveString("X-MoonHarness-Run-Id")] = run_id
  }
  let server = @http.Server(
    @socket.Addr::parse("127.0.0.1:\{port}"),
    reuse_addr=true,
    headers~,
  )
  defer server.close()
  let bound = server.addr.port()
  if port == 0 && @env.get_env_var("MOONHARNESS_READY_PORT_FILE") is Some(path) {
    @fs.write_file(path, bound.to_string())
  }
  println("\{role} listening on \{bound}")
  server.run_forever(allow_failure=true, async fn(request, _, connection) {
    match (role, request.path) {
      (_, "/health") => reply(connection, 200, "OK", "ready")
      ("auth", "/identity") => reply(connection, 200, "OK", "demo-user")
      ("storage", "/item") => reply(connection, 200, "OK", "integration-record")
      ("api", "/summary") => {
        let identity = fetch(published_port("auth", 18081), "/identity")
        let item = fetch(published_port("storage", 18082), "/item")
        reply(connection, 200, "OK", "\{identity}:\{item}")
      }
      _ => reply(connection, 404, "Not Found", "")
    }
  })
}

///|
async fn main {
  match @env.args()[1:] {
    ["smoke"] => {
      let actual = fetch(published_port("api", 18080), "/summary")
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
