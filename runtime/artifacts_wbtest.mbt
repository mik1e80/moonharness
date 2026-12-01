///|
async test "a report publication failure leaves no regular completion marker" {
  let directory = ".moonharness/report-write-test-\{@env.now()}"
  @fs.mkdir(directory, recursive=true)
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
  let directory = ".moonharness/log-write-test-\{@env.now()}"
  @fs.mkdir(directory, recursive=true)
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
    let program = if (Some(@fs.kind("/bin/echo")) catch { _ => None })
      is Some(Regular) {
      "/bin/echo"
    } else {
      "_build/native/debug/build/examples/fixture/fixture.exe"
    }
    let args = if program == "/bin/echo" {
      ["hello"]
    } else {
      ["echo", "hello"]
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
