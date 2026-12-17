///|
async test "a report publication failure leaves no regular completion marker" {
  let directory = @fs.tmpdir(prefix="mh-report-write-test-")
  defer @fs.rmdir(directory, recursive=true)
  @fs.mkdir(directory + "/report.json")
  let published = Some(publish_artifact(directory, "report.json", "{}")) catch {
    _ => None
  }
  assert_eq(published, None)
  guard @fs.kind(directory + "/report.json") is Directory else {
    fail("report publication replaced the existing directory")
  }
}

///|
async test "log capture propagates a write failure" {
  let directory = @fs.tmpdir(prefix="mh-log-write-test-")
  defer @fs.rmdir(directory, recursive=true)
  let output = @fs.open(
    directory + "/log",
    mode=WriteOnly,
    create_mode=CreateNew,
  )
  defer output.close()
  let (input, sink) = @process.read_from_process()
  defer input.close()
  defer sink.close()
  let status = @async.with_task_group(async fn(group) {
    let (program, args) = if @async.platform is Windows {
      ("cmd.exe", ["/d", "/c", "echo hello"])
    } else {
      ("/bin/echo", ["hello"])
    }
    let process = @process.spawn(group, program, args, stdout=sink)
    let closed = @fs.open(directory + "/log", mode=ReadOnly)
    defer closed.close()
    let result = Some(capture(input, closed)) catch { _ => None }
    assert_eq(result, None)
    process.wait()
  })
  assert_eq(status, 0)
}

///|
test "startup deadline separates active roots from queued and shared descendants" {
  let input =
    #|{"version":1,"services":[
    #|{"name":"ui","program":"x","depends_on":["api"]},
    #|{"name":"a","program":"x"},{"name":"b","program":"x"},
    #|{"name":"api","program":"x","depends_on":["a","b"]},
    #|{"name":"queued","program":"x"},{"name":"ready","program":"x"}]}
  let graph = @harness.Graph::build(@harness.parse_config(input).services)
  let events = []
  for name in ["a", "ready"] {
    record(events, "service_starting", service=name)
  }
  record(events, "service_ready", service="ready")
  let one = startup_timeout(graph, events.copy())
  assert_eq(one.service, Some("a"))
  assert_eq(one.affected, ["api", "ui"])
  let both = startup_timeout(graph, events, active="b")
  assert_eq(both.service, None)
  assert_eq(both.affected, ["api", "ui"])
  assert_eq(
    events.filter_map(e => {
      if e.event == "startup_timed_out" {
        e.service
      } else {
        None
      }
    }),
    ["a", "b"],
  )
}

///|
async test "invalid scenario commands are rejected before creating a run directory" {
  let root = @fs.tmpdir(prefix="moonharness-invalid-scenario-")
  defer @fs.rmdir(root, recursive=true)
  let output = root + "/runs"
  let config = @harness.parse_config(
    "{\"version\":1,\"services\":[{\"name\":\"worker\",\"program\":\"unused\"}]}",
  )
  for command in [[""], ["unused", "bad\u0000argument"]] {
    let rejected = try {
      ignore(run(config, command, output_root=output))
      false
    } catch {
      error => "\{error}".contains("invalid scenario command argument")
    }
    assert_true(rejected)
    assert_false(@fs.exists(output))
  }
}

///|
async test "sidecar publication errors prevent a successful completion marker" {
  let config = @harness.parse_config(
    (
      #|{"version":1,"services":[{"name":"one","program":"unused"}]}
    ),
  )
  for name in ["events.jsonl", "services.json"] {
    let directory = @fs.tmpdir(prefix="mh-sidecar-")
    defer @fs.rmdir(directory, recursive=true)
    // Block the rename while keeping the report destination writable.
    @fs.mkdir(directory + "/" + name)
    let session : Session = {
      graph: config.validate(),
      config,
      directory,
      fixture_directory: directory + "/fixture",
      events: [],
      children: [None],
      resources: [],
      probes: [None],
      scenario: None,
      scenario_exit: None,
    }
    let report : RunReport = {
      version: 1,
      run_id: "test",
      success: true,
      failure: None,
      events: [],
      scenario_exit_code: None,
    }
    let result = Some(session.publish(report)) catch { _ => None }
    assert_eq(result, None)
    assert_true(@fs.exists(directory + "/" + name + ".tmp"))
    assert_false(@fs.exists(directory + "/report.json"))
  }
}
