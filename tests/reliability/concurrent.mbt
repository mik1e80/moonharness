///|
async fn run_isolated(
  root : String,
  cli : String,
  program : String,
  id : String,
) -> String {
  let cwd = root + "/" + id
  @fs.mkdir(cwd)
  let config : Json = {
    "version": 1,
    "limits": { "max_parallel": 1 },
    "services": [
      {
        "name": "first",
        "program": Json(program),
        "args": ["mark-cwd"],
        "cwd": Json(cwd),
      },
      { "name": "second", "program": Json(program), "args": ["idle"] },
    ],
  }
  let file = cwd + "/config.json"
  @fs.write_file(file, config.stringify())
  let (code, out, err) = @process.collect_output(
    cli,
    [
      "run",
      "--config",
      file,
      "--",
      program,
      "await-markers",
      root + "/one/started",
      root + "/two/started",
    ],
    cwd=root,
  )
  guard code == 0 else {
    let details = @fs.read_file(out.text().trim()).text() catch {
      _ => out.text()
    }
    fail(err.text() + details)
  }
  assert_eq(@fs.read_file(cwd + "/started").text(), "ready")
  let path = out.text().trim().to_owned()
  let report = @json.parse(@fs.read_file(path).text())
  guard report
    is {
      "success": true,
      "events": Array(events),
      "run_id": String(run_id),
      ..
    } else {
    fail("expected a successful run")
  }
  let transitions = events.filter_map(event => {
    match event {
      { "event": "service_starting", "service": String(name), .. } =>
        Some("start " + name)
      { "event": "service_ready", "service": String(name), .. } =>
        Some("ready " + name)
      _ => None
    }
  })
  assert_eq(transitions, [
    "start first", "ready first", "start second", "ready second",
  ])
  assert_true(path.contains(run_id))
  run_id
}

///|
async fn verify_concurrent_runs() -> Unit {
  let root = @fs.tmpdir(prefix="mh-concurrent-")
  defer @fs.rmdir(root, recursive=true)
  let cli = @fs.realpath(Cli)
  let program = @fs.realpath(Fixture)
  @async.with_task_group(async fn(group) {
    let first = group.spawn(() => run_isolated(root, cli, program, "one"))
    let second = run_isolated(root, cli, program, "two")
    assert_true(first.wait() != second)
  })
  assert_eq(@fs.readdir(root + "/.moonharness").length(), 2)
  println("PASS concurrent CLI cold start, service cwd and max_parallel")
}
