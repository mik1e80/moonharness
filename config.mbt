///|
pub extend ConfigError with Show::{to_string, output}

///|
fn valid_service_name(name : String) -> Bool {
  name.length() > 0 &&
  name.length() <= 64 &&
  name
  .to_array()
  .all(fn(c) {
    (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_'
  })
}

///|
fn invalid(path : String, message : String) -> ConfigError {
  InvalidConfig(path, message)
}

///|
fn fields(
  value : Json,
  path : String,
  allowed : Array[String],
) -> Map[String, Json] raise ConfigError {
  guard value is Object(object) else { raise invalid(path, "expected object") }
  for key in object.keys() {
    guard allowed.contains(key) else {
      raise invalid("\{path}.\{key}", "unknown field")
    }
  }
  object
}

///|
fn string_field(
  object : Map[String, Json],
  key : String,
  path : String,
  default? : String,
) -> String raise ConfigError {
  match object.get(key) {
    Some(String(value)) if value.length() > 0 && !value.contains("\u0000") =>
      value
    None if default is Some(value) => value
    _ => raise invalid("\{path}.\{key}", "expected nonempty string without NUL")
  }
}

///|
fn integer_field(
  object : Map[String, Json],
  key : String,
  path : String,
  min : Int32,
  max : Int32,
  default? : Int32,
) -> Int32 raise ConfigError {
  match object.get(key) {
    Some(Number(value, ..)) if value >= min.to_double() &&
      value <= max.to_double() &&
      value == value.to_int().to_double() => value.to_int()
    None if default is Some(value) => value
    _ => raise invalid("\{path}.\{key}", "expected integer in \{min}..\{max}")
  }
}

///|
fn strings(
  object : Map[String, Json],
  key : String,
  path : String,
) -> Array[String] raise ConfigError {
  match object.get(key) {
    None => []
    Some(Array(values)) if values.length() <= 256 =>
      values.mapi(fn(i, value) raise ConfigError {
        guard value is String(s) && !s.contains("\u0000") else {
          raise invalid("\{path}.\{key}[\{i}]", "expected string without NUL")
        }
        s
      })
    _ =>
      raise invalid("\{path}.\{key}", "expected array of at most 256 strings")
  }
}

///|
fn readiness(value : Json?, path : String) -> Probe raise ConfigError {
  guard value is Some(value) else { return Alive }
  let object = fields(value, path, [
    "kind", "host", "port", "path", "status", "timeout_ms", "verify_run_id",
  ])
  let kind = string_field(object, "kind", path)
  let host = string_field(object, "host", path, default="127.0.0.1")
  guard host == "127.0.0.1" || host == "::1" else {
    raise invalid("\{path}.host", "expected a numeric loopback address")
  }
  let port = integer_field(object, "port", path, 0, 65535)
  guard port > 0 ||
    (kind == "http" && object.get("verify_run_id") is Some(True)) else {
    raise invalid(
      path + ".port",
      "port 0 requires HTTP with verify_run_id enabled",
    )
  }
  let timeout = integer_field(
    object,
    "timeout_ms",
    path,
    1,
    600000,
    default=10000,
  )
  match kind {
    "tcp" if !object.contains("path") &&
      !object.contains("status") &&
      !object.contains("verify_run_id") => Tcp(host, port, timeout)
    "http" => {
      let route = string_field(object, "path", path, default="/")
      guard route.has_prefix("/") &&
        !route.has_prefix("//") &&
        route.to_array().all(fn(c) { c > ' ' && c <= '~' && c != '#' }) else {
        raise invalid("\{path}.path", "expected an ASCII origin-form HTTP path")
      }
      let status = integer_field(object, "status", path, 100, 599, default=200)
      match object.get("verify_run_id") {
        None | Some(False) => Http(host, port, route, status, timeout)
        Some(True) => HttpSession(host, port, route, status, timeout)
        _ => raise invalid(path + ".verify_run_id", "expected boolean")
      }
    }
    _ =>
      raise invalid("\{path}.kind", "expected tcp or http with matching fields")
  }
}

///|
/// Parse a version 1 JSON config, rejecting unknown fields and unsafe names.
pub fn parse_config(input : String) -> Config raise ConfigError {
  guard input.length() <= 1_048_576 else {
    raise invalid("$", "configuration exceeds size limit")
  }
  let value = @json.parse(input) catch {
    error => raise invalid("$", "\{error}")
  }
  let root = fields(value, "$", ["version", "limits", "services"])
  ignore(integer_field(root, "version", "$", 1, 1))
  let bounds_path = "$.limits"
  let bounds = match root.get("limits") {
    None => {}
    Some(value) =>
      fields(value, bounds_path, [
        "max_parallel", "startup_timeout_ms", "shutdown_grace_ms", "scenario_timeout_ms",
      ])
  }
  let limits : Limits = {
    max_parallel: integer_field(
      bounds,
      "max_parallel",
      bounds_path,
      1,
      64,
      default=4,
    ),
    startup_timeout_ms: integer_field(
      bounds,
      "startup_timeout_ms",
      bounds_path,
      1,
      600000,
      default=30000,
    ),
    shutdown_grace_ms: integer_field(
      bounds,
      "shutdown_grace_ms",
      bounds_path,
      1,
      30000,
      default=3000,
    ),
    scenario_timeout_ms: integer_field(
      bounds,
      "scenario_timeout_ms",
      bounds_path,
      1,
      3600000,
      default=60000,
    ),
  }
  guard root.get("services") is Some(Array(values)) &&
    values.length() > 0 &&
    values.length() <= 256 else {
    raise invalid("$.services", "expected 1 to 256 services")
  }
  let services = values.mapi(fn(i, value) raise ConfigError {
    let path = "$.services[\{i}]"
    let object = fields(value, path, [
      "name", "program", "args", "cwd", "depends_on", "ready",
    ])
    let name = string_field(object, "name", path)
    guard valid_service_name(name) else {
      raise invalid(
        "\{path}.name",
        "use up to 64 ASCII lowercase letters, digits, hyphens or underscores",
      )
    }
    let cwd = if object.contains("cwd") {
      Some(string_field(object, "cwd", path))
    } else {
      None
    }
    {
      name,
      program: string_field(object, "program", path),
      args: strings(object, "args", path),
      cwd,
      depends_on: strings(object, "depends_on", path),
      ready: readiness(object.get("ready"), "\{path}.ready"),
    }
  })
  let config : Config = { limits, services, }
  validate_values(config)
  config
}
