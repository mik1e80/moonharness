///|
fn Session::port_file(self : Session, name : String) -> String {
  self.fixture_directory + "/service-" + name + ".port"
}

///|
fn Session::environment(
  self : Session,
  target : @harness.Service?,
) -> Map[String, String] {
  let env = Map([("MOONHARNESS_FIXTURE_DIR", self.fixture_directory)])
  if target is Some(s) &&
    (s.ready is Tcp(_, 0, _) || s.ready is Http(_, 0, _, _, _)) {
    env["MOONHARNESS_PORT_FILE"] = self.port_file(s.name)
  }
  for i, s in self.config.services {
    if target is Some(service) && !service.depends_on.contains(s.name) {
      continue
    }
    if self.traces[i].fields.get("port") is Some(Number(n, ..)) {
      env["MOONHARNESS_DEP_" + s.name] = n.to_int().to_string()
    }
  }
  env
}

///|
async fn published_port(file : String, trace : Trace) -> Int32 {
  trace.fields["last_error"] = "waiting for service port"
  while !@fs.exists(file) {
    @async.sleep(10)
  }
  let port = try {
    let raw = @fs.read_file(file).text().trim().to_owned()
    let n = @string.parse_int(raw)
    guard n > 0 && n <= 65535 && raw == n.to_string() else {
      fail("invalid port")
    }
    n
  } catch {
    e => {
      if @async.is_being_cancelled() {
        raise e
      }
      trace.fields["last_error"] = "invalid port file"
      return 0
    }
  }
  trace.fields.remove("last_error")
  port
}
