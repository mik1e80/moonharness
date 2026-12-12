///|
extern "c" fn exit_process(code : Int32) = "exit"

///|
const Usage = "Usage: moonharness validate|plan --config FILE\n       moonharness run --config FILE [-- PROGRAM [ARG ...]]\n       moonharness report --latest|FILE"

///|
async fn read_config(path : String) -> @harness.Config {
  guard @fs.kind(path) is Regular else {
    fail("configuration must be a regular local file")
  }
  let input = @fs.open(path, mode=ReadOnly)
  defer input.close()
  guard input.kind() is Regular else {
    fail("configuration must be a regular local file")
  }
  let size = input.size()
  guard size <= 1_048_576L else { fail("configuration exceeds 1 MiB") }
  let contents = input.read_exactly_at(size.to_int(), position=0L)
  let config = @harness.parse_config(@utf8.decode(contents))
  for index, service in config.services {
    if service.cwd is Some(path) {
      let location = "$.services[\{index}].cwd"
      let resolved = @fs.realpath(path) catch {
        error => fail("\{location}: \{error}")
      }
      let kind = @fs.kind(resolved) catch {
        error => fail("\{location}: \{error}")
      }
      guard kind is Directory else { fail("\{location}: expected a directory") }
    }
  }
  config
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
        if latest is Some(previous) && previous >= candidate {
          continue
        }
        latest = Some(candidate)
      }
    }
  }
  match latest {
    Some((_, _, path)) => path
    None => fail("no completed run report")
  }
}

///|
async fn command(args : ArrayView[String]) -> Int32 {
  match args {
    ["--help"] | ["-h"] => {
      println(Usage)
      0
    }
    ["report", path] => {
      let path = if path == "--latest" { latest_report() } else { path }
      println(@fs.read_file(path).text())
      0
    }
    ["validate", "--config", path] => {
      let config = read_config(path)
      ignore(@harness.Graph::build(config.services))
      println("valid")
      0
    }
    ["plan", "--config", path] => {
      let graph = @harness.Graph::build(read_config(path).services)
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
        ["--", program, .. rest] => [program, ..rest]
        _ => fail(Usage)
      }
      let (report, report_path) = @runtime.run(
        read_config(path),
        scenario,
        reap_orphans=true,
      )
      println(report_path)
      if report.success {
        0
      } else {
        1
      }
    }
    _ => fail(Usage)
  }
}

///|
async fn main {
  @signal.set_global_cancellation_signals([SIGINT, SIGTERM])
  let code = command(@env.args()[1:]) catch {
    error => {
      @async.protect_from_cancel(() => {
        @io.Writer::write(@stdio.stderr, "moonharness: \{error}\n")
      })
      2
    }
  }
  if code != 0 {
    exit_process(code)
  }
}
