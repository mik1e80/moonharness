///|
const Fixture = "_build/native/debug/build/examples/fixture/fixture.exe"

///|
const Cli = "_build/native/debug/build/cmd/moonharness/moonharness.exe"

///|
async fn verify_cli_boundaries(root : String) -> Unit {
  let invalid = root + "/invalid.json"
  @fs.write_file(
    invalid, "{\"version\":1,\"services\":[{\"name\":\"../outside\",\"program\":\"unused\"}]}",
  )
  let (reject, _, err) = @process.collect_output(Cli, [
    "validate", "--config", invalid,
  ])
  assert_eq(reject, 2)
  assert_true(err.text().contains("$.services[0].name"))
  @fs.write_file(
    invalid, "{\"version\":1,\"services\":[{\"name\":\"missing\",\"program\":\"a-program-that-does-not-exist\"}]}",
  )
  for action in ["validate", "plan"] {
    let (status, _, error) = @process.collect_output(Cli, [
      action, "--config", invalid,
    ])
    guard status == 0 else { fail(error.text()) }
  }
  println("PASS validation and planning never execute configured programs")
}

///|
async fn verify_run(root : String, round : Int32, check_proc : Bool) -> Unit {
  let program = @fs.realpath(Fixture)
  let input =
    #|{"version":1,"services":[{"name":"fixture","program":"unused","args":["idle"]}]}
  let config = @harness.parse_config(input)
  let config = {
    ..config,
    services: config.services.map(fn(service) { { ..service, program, } }),
  }
  let literal = "argument with spaces, * and ; kept verbatim"
  let command = match round {
    0 => [program, "write-fixture", literal]
    1 => [program, "large-log"]
    _ => []
  }
  let (report, path) = @runtime.run(
    config,
    command,
    output_root=root,
    reap_orphans=check_proc,
  )
  guard report.success else {
    fail("round \{round}: \{report.to_json().stringify()}")
  }
  let directory = path[:path.length() - "/report.json".length()].to_owned()
  let summary = @json.parse(@fs.read_file(directory + "/services.json").text())
  guard summary is { "services": Array(services), .. } && services is [entry] else {
    fail("round \{round}: invalid service list")
  }
  guard entry
    is {
      "name": "fixture",
      "status": "stopped",
      "pid": Number(pid, ..),
      "stdout_log": "service-fixture.stdout.log",
      "stderr_log": "service-fixture.stderr.log",
      ..
    } else {
    fail("round \{round}: invalid service summary \{entry.stringify()}")
  }
  let scratch = Some(@fs.kind(directory + "/fixture")) catch { _ => None }
  assert_eq(scratch, None)
  if check_proc {
    let live = Some(@fs.kind("/proc/\{pid.to_int()}")) catch { _ => None }
    assert_eq(live, None)
  }
  if round == 0 {
    let events = @fs.read_file(directory + "/events.jsonl").text()
    let mut count = 0
    for line in events.split("\n") {
      if line.is_empty() {
        continue
      }
      let event = @json.parse(line.to_owned())
      guard event is { "run_id": String(id), "sequence": Number(seq, ..), .. } else {
        fail("invalid event row")
      }
      assert_eq(id, report.run_id)
      assert_eq(seq.to_int(), count)
      count += 1
    }
    assert_eq(count, report.events.length())
    assert_eq(
      @fs.read_file(directory + "/scenario.stdout.log").text().trim().to_owned(),
      literal,
    )
    println("PASS versioned sidecars and literal argument forwarding")
  }
  if round == 1 {
    let log = @fs.open(directory + "/scenario.stdout.log", mode=ReadOnly)
    let size = log.size()
    log.close()
    assert_eq(size, 1_048_576L)
    assert_true(
      report.events
      .iter()
      .any(fn(event) {
        event.event == "log_capture" &&
        event.service is None &&
        event.detail == Some("truncated")
      }),
    )
  }
  @fs.rmdir(directory, recursive=true)
}

///|
async fn main {
  let root = ".moonharness/reliability-\{@env.now()}"
  @fs.mkdir(root, recursive=true)
  defer @fs.rmdir(root, recursive=true)
  let check_proc = @env.args().contains("--check-proc")
  let stress = @env.args().contains("--stress")
  let rounds = if stress { 1000 } else { 100 }
  @async.with_timeout(180000, async fn() {
    verify_cli_boundaries(root)
    for round in 0..<rounds {
      verify_run(root, round, check_proc)
    }
    println("PASS consecutive start/cleanup/publication rounds: \{rounds}")
    if stress {
      for _ in 0..<50 {
        @async.with_task_group(async fn(group) {
          group.spawn_bg(() => verify_run(root, 2, check_proc))
          verify_run(root, 2, check_proc)
        })
      }
      println("PASS 50 pairs of concurrent sessions")
    }
  })
}
