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
