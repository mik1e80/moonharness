///|
extern "c" fn exit_process(code : Int32) = "exit"

///|
const Usage = "Usage: moonharness validate|plan --config FILE\n       moonharness run --config FILE [--inherit-env NAMES] [--redact-env NAMES] [-- PROGRAM [ARG ...]]\n       moonharness run --config FILE --scenarios FILE\n       moonharness report --latest|FILE\n       moonharness report --junit FILE\n       moonharness report --compare BEFORE AFTER\n       moonharness prune --keep COUNT [--apply]"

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
async fn report_entries(root : String) -> Array[(String, Int64, Int32)] {
  let entries = @fs.readdir(root, sort=true)
  let reports = []
  for name in entries {
    let directory = "\{root}/\{name}"
    let kind = Some(@fs.kind(directory, follow_symlink=false)) catch {
      _ => None
    }
    guard kind is Some(Directory) else { continue }
    let path = directory + "/report.json"
    if (Some(@fs.kind(path, follow_symlink=false)) catch { _ => None })
      is Some(Regular) {
      let timestamp = try {
        let file = @fs.open(path, mode=ReadOnly)
        defer file.close()
        Some(file.mtime())
      } catch {
        _ => None
      }
      if timestamp is Some((seconds, nanos)) {
        reports.push((path, seconds, nanos))
      }
    }
  }
  reports.sort_by((a, b) => {
    if a.1 != b.1 {
      b.1.compare(a.1)
    } else if a.2 != b.2 {
      b.2.compare(a.2)
    } else {
      b.0.compare(a.0)
    }
  })
  reports
}

///|
async fn latest_report(root~ : String = ".moonharness") -> String {
  match report_entries(root).get(0) {
    Some((path, _, _)) => path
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
    ["report", "--compare", before, after] => {
      let previous = read_report_file(before)
      let current = read_report_file(after)
      println(compare_reports(previous, current).stringify())
      0
    }
    ["report", "--junit", path] => {
      println(junit_report(read_report_file(path)))
      0
    }
    ["prune", "--keep", count, .. options] => {
      let apply = match options {
        [] => false
        ["--apply"] => true
        _ => fail(Usage)
      }
      for path in prune_reports(".moonharness", @string.parse_int(count), apply) {
        println(path)
      }
      0
    }
    ["report", path] => {
      let path = if path == "--latest" { latest_report() } else { path }
      println(@fs.read_file(path).text())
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
    ["run", "--config", path, "--scenarios", scenarios] =>
      run_scenarios(read_config(path), read_scenarios(scenarios))
    ["run", "--config", path, .. tail] => {
      let (scenario, allowlist, secrets) = run_options(tail, None, [])
      let (report, report_path) = @runtime.run(
        read_config(path),
        scenario,
        reap_orphans=true,
        env_allowlist?=allowlist,
        redact_logs=secrets,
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
