///|
fn check_range(
  value : Int32,
  min : Int32,
  max : Int32,
  path : String,
) -> Unit raise ConfigError {
  guard value >= min && value <= max else {
    raise invalid(path, "expected integer in \{min}..\{max}")
  }
}

///|
fn check_command_value(
  value : String,
  path : String,
  allow_empty~ : Bool = false,
) -> Unit raise ConfigError {
  guard (allow_empty || value != "") && !value.contains("\u0000") else {
    raise invalid(path, "invalid command string")
  }
}

///|
fn validate_values(config : Config) -> Unit raise ConfigError {
  let limits = config.limits
  check_range(limits.max_parallel, 1, 64, "$.limits.max_parallel")
  check_range(
    limits.startup_timeout_ms,
    1,
    600000,
    "$.limits.startup_timeout_ms",
  )
  check_range(limits.shutdown_grace_ms, 1, 30000, "$.limits.shutdown_grace_ms")
  check_range(
    limits.scenario_timeout_ms,
    1,
    3600000,
    "$.limits.scenario_timeout_ms",
  )
  check_range(config.services.length(), 1, 256, "$.services")
  let endpoints : Map[(String, Int32), String] = Map([])
  for i, service in config.services {
    let path = "$.services[\{i}]"
    guard valid_service_name(service.name) else {
      raise invalid(
        path + ".name",
        "use 1 to 64 ASCII lowercase letters, digits, hyphens or underscores",
      )
    }
    check_command_value(service.program, path + ".program")
    if service.cwd is Some(cwd) {
      check_command_value(cwd, path + ".cwd")
    }
    check_range(service.args.length(), 0, 256, path + ".args")
    for j, arg in service.args {
      check_command_value(arg, "\{path}.args[\{j}]", allow_empty=true)
    }
    check_range(service.depends_on.length(), 0, 256, path + ".depends_on")
    if service.ready
      is (Http(_, _, route, status, _) | HttpSession(_, _, route, status, _)) {
      guard route.has_prefix("/") &&
        !route.has_prefix("//") &&
        route.to_array().all(fn(c) { c > ' ' && c <= '~' && c != '#' }) else {
        raise invalid(
          path + ".ready.path",
          "expected an ASCII origin-form HTTP path",
        )
      }
      check_range(status, 100, 599, path + ".ready.status")
    }
    let (host, port, timeout) = match service.ready {
      Alive => continue
      Tcp(host, port, timeout)
      | Http(host, port, _, _, timeout)
      | HttpSession(host, port, _, _, timeout) => (host, port, timeout)
    }
    guard host == "127.0.0.1" || host == "::1" else {
      raise invalid(path + ".ready.host", "expected a numeric loopback address")
    }
    let dynamic = port == 0 && service.ready is HttpSession(_, _, _, _, _)
    check_range(port, if dynamic { 0 } else { 1 }, 65535, path + ".ready.port")
    check_range(timeout, 1, 600000, path + ".ready.timeout_ms")
    if dynamic {
      continue
    }
    if endpoints.get((host, port)) is Some(other) {
      raise invalid(
        path + ".ready.port",
        "endpoint already reserved by service '\{other}'",
      )
    }
    endpoints[(host, port)] = service.name
  }
}

///|
/// Validate a configuration built in code and return its dependency graph.
/// Pass the result of `parse_config` here when planning without starting a session.
pub fn Config::validate(self : Config) -> Graph raise ConfigError {
  validate_values(self)
  Graph::build(self.services)
}
