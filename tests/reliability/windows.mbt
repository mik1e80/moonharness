///|
extern "c" fn windows_live(pid : Int32) -> Int32 = "mh_test_live"

///|
async fn verify_windows_tree(mode : String) -> Unit {
  let root = @fs.tmpdir(prefix="mh-job-")
  defer @fs.rmdir(root, recursive=true)
  let marker = root + "/pid"
  let fixture = @fs.realpath(Fixture)
  let input : Json = {
    "version": 1,
    "limits": { "scenario_timeout_ms": 1500, "shutdown_grace_ms": 150 },
    "services": [
      {
        "name": "parent",
        "program": Json(fixture),
        "args": ["tree", Json(mode), Json(marker)],
      },
    ],
  }
  @fs.write_file(root + "/config.json", input.stringify())
  let cli = @fs.realpath(Cli)
  @async.with_task_group(async fn(group) {
    if mode == "interrupt" {
      let process = @process.spawn(
        group,
        cli,
        ["run", "--config", "config.json", "--", fixture, "idle"],
        cwd=root,
        cancel_handler=@process.hard_cancel(),
      )
      while !@fs.exists(marker) {
        guard process.try_wait() is None else {
          fail("CLI exited before marker")
        }
        @async.sleep(10)
      }
      let pid = @string.parse_int(@fs.read_file(marker).text())
      assert_eq(windows_live(pid), 1)
      process.cancel()
      ignore(process.wait())
      for _ in 0..<100 {
        if windows_live(pid) == 0 {
          break
        }
        @async.sleep(10)
      }
      assert_eq(windows_live(pid), 0)
      println("PASS Windows job cleanup after CLI termination")
      return
    }
    let task = group.spawn(() => {
      @process.collect_output(
        cli,
        ["run", "--config", "config.json", "--", fixture, "idle"],
        cwd=root,
      )
    })
    while !@fs.exists(marker) {
      if task.try_wait() is Some((_, _, err)) {
        fail(err.text())
      }
      @async.sleep(10)
    }
    let pid = @string.parse_int(@fs.read_file(marker).text())
    assert_eq(windows_live(pid), 1)
    let (code, out, err) = task.wait()
    guard code == 1 else { fail(err.text()) }
    let report = @json.parse(@fs.read_file(out.text().trim().to_owned()).text())
    guard report is { "failure": { "phase": "scenario", .. }, .. } else {
      fail(report.stringify())
    }
    if mode == "crash" {
      assert_true(report is { "failure": { "service": "parent", .. }, .. })
    } else {
      assert_true(
        report
        is { "failure": { "message": "scenario deadline exceeded", .. }, .. },
      )
    }
    for _ in 0..<100 {
      if windows_live(pid) == 0 {
        break
      }
      @async.sleep(10)
    }
    assert_eq(windows_live(pid), 0)
    println("PASS Windows job cleanup after " + mode)
  })
}
