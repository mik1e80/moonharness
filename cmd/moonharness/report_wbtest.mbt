///|
async test "latest report follows completion time and skips unfinished runs" {
  let root = @fs.tmpdir(prefix="moonharness-latest-")
  defer @fs.rmdir(root, recursive=true)
  for name in ["1", "2", "3", "4"] {
    @fs.mkdir(root + "/" + name)
  }
  @fs.write_file(root + "/4/report.json.tmp", "{}")
  @fs.mkdir(root + "/4/report.json")
  let empty = try {
    ignore(latest_report(root~))
    false
  } catch {
    _ => true
  }
  assert_true(empty)
  // Neither end of the directory listing is the latest completed report.
  @fs.write_file(root + "/1/report.json", "{}")
  @fs.write_file(root + "/3/report.json", "{}")
  @async.sleep(50)
  let newest = root + "/2/report.json"
  @fs.write_file(newest, "{\"success\":false}")
  assert_eq(latest_report(root~), newest)
}

///|
test "mtime ties use lexical paths, including unequal lengths" {
  let a = (1L, 5, "9/report.json")
  let b = (1L, 5, "10/report.json")
  assert_true(at_least_as_recent(a, b))
  assert_false(at_least_as_recent(b, a))
  assert_false(at_least_as_recent(a, (1L, 6, "0")))
}

///|
test "display native paths without changing POSIX filenames" {
  assert_eq(
    display_path("C:\\runs/id/report.json"),
    "C:\\runs\\id\\report.json",
  )
  assert_eq(
    display_path("\\\\host\\share/id/report.json"),
    "\\\\host\\share\\id\\report.json",
  )
  assert_eq(display_path("/tmp/a\\b/report.json"), "/tmp/a\\b/report.json")
}

///|
async test "cwd diagnostic identifies the field without a source location" {
  let root = @fs.tmpdir(prefix="mh-cli-")
  defer @fs.rmdir(root, recursive=true)
  let file = root + "/config.json"
  let service : Json = { "name": "a", "program": "x", "cwd": Json(file) }
  let config : Json = { "version": 1, "services": [service] }
  @fs.write_file(file, config.stringify())
  let message = try {
    ignore(read_config(file))
    ""
  } catch {
    e => diagnostic(e)
  }
  assert_eq(message, "$.services[0].cwd: expected a directory")
}

///|
async test "missing cwd reports the field and path without OS internals" {
  let root = @fs.tmpdir(prefix="mh-cwd-")
  defer @fs.rmdir(root, recursive=true)
  let file = root + "/config.json"
  let missing = root + "/no such directory"
  let service : Json = { "name": "a", "program": "x", "cwd": Json(missing) }
  let config : Json = { "version": 1, "services": [service] }
  @fs.write_file(file, config.stringify())
  let message = try {
    ignore(read_config(file))
    ""
  } catch {
    e => diagnostic(e)
  }
  assert_eq(
    message,
    "$.services[0].cwd: directory does not exist or is inaccessible: \{Json(missing).stringify()}",
  )
}

///|
async test "empty scenario program is a CLI input error" {
  let message = try {
    ignore(command(["run", "--config", "unused", "--", ""]))
    ""
  } catch {
    e => diagnostic(e)
  }
  assert_eq(message, "scenario program must not be empty")
}

///|
async test "CLI version is derived from the embedded module declaration" {
  assert_eq(module_version("name = \"demo/cli\"\nversion=\"9.8.7\""), "9.8.7")
  assert_eq(
    module_version(module_manifest),
    module_version(@fs.read_file("moon.mod").text()),
  )
}

///|
async test "missing configuration is a concise input error for all commands" {
  let root = @fs.tmpdir(prefix="mh-missing-")
  defer @fs.rmdir(root, recursive=true)
  let path = root + "/missing file.json"
  for verb in ["validate", "plan", "run"] {
    let message = try {
      ignore(command([verb, "--config", path]))
      ""
    } catch {
      e => diagnostic(e)
    }
    assert_eq(
      message,
      "configuration does not exist or is inaccessible: \{Json(path).stringify()}",
    )
  }
}

///|
async test "report rejects corrupt latest without silently falling back" {
  let root = @fs.tmpdir(prefix="mh-invalid-")
  defer @fs.rmdir(root, recursive=true)
  @fs.mkdir(root + "/run")
  let file = root + "/run/report.json"
  let valid =
    #|{"version":1,"run_id":"run","success":true,"events":[{"sequence":0,"timestamp_ms":"1","event":"session_started"},{"sequence":1,"timestamp_ms":"2","event":"session_finished"}]}
  @fs.write_file(file, valid)
  assert_eq(read_report(file), valid)
  for
    bad in [
      "{",
      "{\"version\":1,\"services\":[]}",
      valid.replace(old=":1,", new=":2,"),
      valid.replace(old="true", new="false"),
      valid.replace(old="session_finished", new="partial"),
    ] {
    @fs.write_file(file, bad)
    let rejected = try {
      ignore(read_report(latest_report(root~)))
      false
    } catch {
      CliError(_) => true
      e => raise e
    }
    assert_true(rejected)
  }
}

///|
test "current and legacy v1 reports validate known typed fields" {
  let legacy =
    #|{"version":1,"run_id":"legacy","success":true,"events":[{"sequence":0,"timestamp_ms":"0","event":"session_started"},{"sequence":1,"timestamp_ms":"18446744073709551615","event":"session_finished"}],"scenario_exit_code":0}
  let current =
    #|{"version":1,"run_id":"run","success":false,"failure":{"phase":"readiness","message":"deadline","affected":["api"],"service":"db","exit_code":-1,"probe":{"kind":"http","endpoint":"127.0.0.1:1/","port":1,"attempts":3,"elapsed_ms":300,"actual_status":503,"expected_status":200,"last_error":"status mismatch"}},"events":[{"sequence":0,"timestamp_ms":"1","event":"session_started"},{"sequence":1,"timestamp_ms":"2","event":"session_finished","detail":"done"}],"scenario":{"status":"not_started","exit_code":null}}
  let passed =
    #|{"version":1,"run_id":"run","success":true,"events":[{"sequence":0,"timestamp_ms":"1","event":"session_started"},{"sequence":1,"timestamp_ms":"2","event":"session_finished"}],"scenario_exit_code":0,"scenario":{"status":"passed","exit_code":0,"stop_exit_code":0,"stdout_log":"scenario.stdout.log","stderr_log":"scenario.stderr.log","logs":{"stdout":{"written_bytes":1048576,"discarded_bytes":10,"truncated":true,"drained":true},"stderr":{"written_bytes":0,"discarded_bytes":0,"truncated":false,"drained":true}}}}
  for input in [legacy, current, passed] {
    assert_true(valid_report(@json.parse(input)))
  }
  for
    bad in [
      legacy.replace(old="18446744073709551615", new="18446744073709551616"),
      legacy.replace(
        old="\"timestamp_ms\":\"0\"",
        new="\"timestamp_ms\":\"not integer\"",
      ),
      legacy.replace(
        old="\"timestamp_ms\":\"0\"",
        new="\"timestamp_ms\":\"01\"",
      ),
      legacy.replace(
        old="\"scenario_exit_code\":0",
        new="\"scenario_exit_code\":1.5",
      ),
      current.replace(
        old="\"affected\":[\"api\"]",
        new="\"affected\":[17,null]",
      ),
      current.replace(old="\"phase\":\"readiness\"", new="\"phase\":\"\""),
      current.replace(old="\"message\":\"deadline\"", new="\"message\":\"\""),
      current.replace(old="\"service\":\"db\"", new="\"service\":1"),
      current.replace(old="\"exit_code\":-1", new="\"exit_code\":2147483648"),
      current.replace(old="\"attempts\":3", new="\"attempts\":-1"),
      current.replace(
        old="\"actual_status\":503",
        new="\"actual_status\":false",
      ),
      current.replace(old="\"detail\":\"done\"", new="\"detail\":null"),
      current.replace(
        old="{\"status\":\"not_started\",\"exit_code\":null}",
        new="false",
      ),
      current.replace(old="\"exit_code\":null", new="\"exit_code\":\"null\""),
      current.replace(
        old="\"status\":\"not_started\"",
        new="\"status\":\"invented\"",
      ),
      passed.replace(
        old="\"written_bytes\":1048576",
        new="\"written_bytes\":-1",
      ),
      passed.replace(old="\"truncated\":true", new="\"truncated\":1"),
    ] {
    assert_false(valid_report(@json.parse(bad)), msg=bad)
  }
}

///|
async test "report rejects oversized and non-regular local input" {
  let root = @fs.tmpdir(prefix="mh-report-bound-")
  defer @fs.rmdir(root, recursive=true)
  let large = root + "/large.json"
  {
    let file = @fs.create(large)
    defer file.close()
    file.write_at(b"x", position=ReportLimit.to_int64())
  }
  let too_large = try {
    ignore(read_report(large))
    ""
  } catch {
    e => diagnostic(e)
  }
  assert_true(too_large.has_prefix("report exceeds 16 MiB:"))

  let nonregular = try {
    ignore(read_report(root))
    ""
  } catch {
    e => diagnostic(e)
  }
  assert_true(nonregular.has_prefix("report must be a regular local file:"))
  let regular = root + "/regular.json"
  @fs.write_file(regular, "{}")
  let encoded = regular + "\u0000"
  // A changed file size must fail rather than yield a partial report.
  let data = FixedArray::make(1, b'\x00')
  assert_eq(read_local_raw(encoded, @utf8.encode(encoded), data, 1), -1)
  if @async.platform is Linux || @async.platform is MacOS {
    let link = root + "/link.json"
    @fs.symlink(target=regular, link)
    defer @fs.remove(link)
    let rejected_link = try {
      ignore(read_report(link))
      false
    } catch {
      CliError(_) => true
      e => raise e
    }
    assert_true(rejected_link)
    let fifo = root + "/fifo"
    assert_eq(@process.run("mkfifo", [fifo]), 0)
    defer @fs.remove(fifo)
    let rejected_fifo = try {
      ignore(read_report(fifo))
      false
    } catch {
      CliError(_) => true
      e => raise e
    }
    assert_true(rejected_fifo)
    // Also verify the native open itself cannot hang if the pathname changes
    // between the preflight metadata lookup and the actual open.
    let terminated = fifo + "\u0000"
    assert_eq(read_local_raw(terminated, @utf8.encode(terminated), data, 1), -1)
  }
}

///|
async test "configuration rejects symlink and FIFO without waiting" {
  let root = @fs.tmpdir(prefix="mh-config-bound-")
  defer @fs.rmdir(root, recursive=true)
  let config = root + "/good.json"
  @fs.write_file(
    config,
    (
      #|{"version":1,"services":[{"name":"a","program":"x"}]}
    ),
  )
  assert_eq(read_config(config).services.length(), 1)
  if @async.platform is Linux || @async.platform is MacOS {
    let link = root + "/link.json"
    @fs.symlink(target=config, link)
    defer @fs.remove(link)
    let fifo = root + "/fifo"
    assert_eq(@process.run("mkfifo", [fifo]), 0)
    defer @fs.remove(fifo)
    for path in [link, fifo] {
      let rejected = try {
        ignore(read_config(path))
        false
      } catch {
        CliError(_) => true
        e => raise e
      }
      assert_true(rejected)
    }
    // Native primitive is shared by both config and report readers.
    let terminated = fifo + "\u0000"
    assert_eq(
      read_local_raw(
        terminated,
        @utf8.encode(terminated),
        FixedArray::make(1, b'\x00'),
        1,
      ),
      -1,
    )
  }
}
