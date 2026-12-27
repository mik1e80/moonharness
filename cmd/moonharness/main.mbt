///|
extern "c" fn exit_process(code : Int32) = "exit"

///|
const Usage = "Usage: moonharness --version\n       moonharness validate|plan --config FILE\n       moonharness run --config FILE [-- PROGRAM [ARG ...]]\n       moonharness report --latest|FILE"

///|
priv suberror CliError {
  CliError(String)
}

///|
fn diagnostic(error : Error) -> String {
  match error {
    CliError(message) => message
    _ => "\{error}"
  }
}

///|
fn display_path(path : String) -> String {
  // The runtime returns absolute paths. A backslash can be a valid Unix filename.
  if path.has_prefix("\\\\") || (path.length() >= 3 && path[1:3] == ":\\") {
    path.replace_all(old="/", new="\\")
  } else {
    path
  }
}

///|
async fn read_config(path : String) -> @harness.Config {
  let kind = @fs.kind(path) catch {
    error => {
      if @async.is_being_cancelled() {
        raise error
      }
      raise CliError(
        "configuration does not exist or is inaccessible: \{Json(path).stringify()}",
      )
    }
  }
  guard kind is Regular else {
    raise CliError("configuration must be a regular local file")
  }
  let input = @fs.open(path, mode=ReadOnly) catch {
    error => {
      if @async.is_being_cancelled() {
        raise error
      }
      raise CliError("cannot open configuration: \{Json(path).stringify()}")
    }
  }
  defer input.close()
  guard input.kind() is Regular else {
    raise CliError("configuration must be a regular local file")
  }
  let size = input.size()
  guard size <= 1_048_576L else {
    raise CliError("configuration exceeds 1 MiB")
  }
  let contents = input.read_exactly_at(size.to_int(), position=0L)
  let config = @harness.parse_config(@utf8.decode(contents))
  for index, service in config.services {
    if service.cwd is Some(path) {
      let location = "$.services[\{index}].cwd"
      let kind = @fs.kind(@fs.realpath(path)) catch {
        _ =>
          raise CliError(
            "\{location}: directory does not exist or is inaccessible: \{Json(path).stringify()}",
          )
      }
      guard kind is Directory else {
        raise CliError("\{location}: expected a directory")
      }
    }
  }
  config
}

///|
fn at_least_as_recent(
  a : (Int64, Int32, String),
  b : (Int64, Int32, String),
) -> Bool {
  if a.0 != b.0 {
    return a.0 > b.0
  }
  if a.1 != b.1 {
    return a.1 > b.1
  }
  let left = a.2.to_array()
  let right = b.2.to_array()
  for i in 0..<left.length().min(right.length()) {
    if left[i] != right[i] {
      return left[i] > right[i]
    }
  }
  left.length() >= right.length()
}

///|
async fn latest_report(root~ : String = ".moonharness") -> String {
  let mut latest : (Int64, Int32, String)? = None
  for name in @fs.readdir(root) {
    let directory = "\{root}/\{name}"
    let kind = Some(@fs.kind(directory, follow_symlink=false)) catch {
      _ => None
    }
    guard kind is Some(Directory) else { continue }
    let path = directory + "/report.json"
    if (Some(@fs.kind(path, follow_symlink=false)) catch { _ => None })
      is Some(Regular) {
      // Run names encode the start, not the completion time. A report may
      // disappear between directory enumeration and opening the file.
      let timestamp = try {
        let file = @fs.open(path, mode=ReadOnly)
        defer file.close()
        Some(file.mtime())
      } catch {
        _ => None
      }
      if timestamp is Some((seconds, nanos)) {
        let candidate = (seconds, nanos, path)
        if latest is Some(previous) && at_least_as_recent(previous, candidate) {
          continue
        }
        latest = Some(candidate)
      }
    }
  }
  match latest {
    Some((_, _, path)) => path
    None => raise CliError("no completed run report")
  }
}

///|
fn module_version(manifest : String) -> String raise {
  for line in manifest.split("\n") {
    if line.split("=").to_array() is [key, value] && key.trim() == "version" {
      if value.trim().split("\"").to_array() is ["", version, ..] &&
        !version.is_empty() {
        return version.to_owned()
      }
    }
  }
  raise CliError("missing version in embedded moon.mod")
}

///|
async fn command(args : ArrayView[String]) -> Int32 {
  match args {
    ["--version"] => {
      println("MoonHarness \{module_version(module_manifest)}")
      0
    }
    ["--help"] | ["-h"] => {
      println(Usage)
      0
    }
    ["report", path] => {
      let path = if path == "--latest" { latest_report() } else { path }
      println(read_report(path))
      0
    }
    ["validate", "--config", path] => {
      let config = read_config(path)
      ignore(config.validate())
      println("valid")
      0
    }
    ["plan", "--config", path] => {
      let graph = read_config(path).validate()
      let result : Json = {
        "layers": Json(graph.layers()),
        "startup_order": Json(graph.startup_order()),
        "shutdown_order": Json(graph.shutdown_order()),
      }
      println(result.stringify())
      0
    }
    ["run", "--config", path, .. tail] => {
      let scenario = match tail {
        [] => []
        ["--", "", ..] => raise CliError("scenario program must not be empty")
        ["--", program, .. rest] => [program, ..rest]
        _ => raise CliError(Usage)
      }
      let config = read_config(path)
      if @winjob.guard_cli() is Some(message) {
        raise CliError(message)
      }
      let (report, report_path) = @runtime.run(
        config,
        scenario,
        reap_orphans=true,
      )
      println(display_path(report_path))
      if report.success {
        0
      } else {
        1
      }
    }
    _ => raise CliError(Usage)
  }
}

///|
async fn main {
  @signal.set_global_cancellation_signals([SIGINT, SIGTERM])
  let code = command(@env.args()[1:]) catch {
    error => {
      @async.protect_from_cancel(() => {
        @io.Writer::write(@stdio.stderr, "moonharness: \{diagnostic(error)}\n")
      })
      2
    }
  }
  if code != 0 {
    exit_process(code)
  }
}

///|
fn valid_report(value : Json) -> Bool {
  guard value is Object(fields) &&
    fields.get("version") is Some(Number(1.0, ..)) &&
    fields.get("run_id") is Some(String(id)) &&
    !id.is_empty() &&
    fields.get("events") is Some(Array(events)) else {
    return false
  }
  guard events.length() >= 2 else { return false }
  for i, item in events {
    guard item is Object(event) &&
      event.get("sequence") is Some(Number(n, ..)) &&
      n == i.to_double() &&
      event.get("timestamp_ms") is Some(String(_)) &&
      event.get("event") is Some(String(name)) &&
      !name.is_empty() else {
      return false
    }
    if (i == 0 && name != "session_started") ||
      (i == events.length() - 1 && name != "session_finished") {
      return false
    }
  }
  match (fields.get("success"), fields.get("failure")) {
    (Some(True), None) => true
    (Some(False), Some(Object(f))) =>
      f.get("phase") is Some(String(_)) &&
      f.get("message") is Some(String(_)) &&
      f.get("affected") is Some(Array(_))
    _ => false
  }
}

///|
async fn read_report(path : String) -> String {
  let input = @fs.read_file(path).text() catch {
    _ => raise CliError("cannot read report: \{display_path(path)}")
  }
  let parsed = @json.parse(input, reject_duplicate_keys=true) catch {
    _ => Json::null()
  }
  guard valid_report(parsed) else {
    raise CliError(
      "invalid or unsupported MoonHarness report: \{display_path(path)}",
    )
  }
  input
}
