///|
async test "latest report follows publication time rather than run name" {
  let root = @fs.tmpdir(prefix="moonharness-latest-")
  defer @fs.rmdir(root, recursive=true)
  let later_start = root + "/9-later-start"
  let earlier_start = root + "/1-earlier-start"
  @fs.mkdir(later_start)
  @fs.mkdir(earlier_start)
  @fs.write_file(later_start + "/report.json", "{}")
  @async.sleep(25)
  let newest = earlier_start + "/report.json"
  @fs.write_file(newest, "{}")
  assert_eq(latest_report(root~), newest)
}

///|
async test "retention previews and removes only owned completed reports" {
  let root = @fs.tmpdir(prefix="moonharness-retain-")
  defer @fs.rmdir(root, recursive=true)
  let older = "1-0-0-0-0-0-0-0-0-0-0-0-0"
  let newer = "2-0-0-0-0-0-0-0-0-0-0-0-0"
  let foreign = "3-0-0-0-0-0-0-0-0-0-0-0-0"
  for name in [older, newer, foreign] {
    let directory = root + "/" + name
    @fs.mkdir(directory)
    let report : Json = {
      "version": 1,
      "run_id": Json(name),
      "events": [{ "event": "session_finished" }],
    }
    @fs.write_file(directory + "/report.json", report.stringify())
    @async.sleep(25)
  }
  @fs.write_file(root + "/" + foreign + "/unmanaged.txt", "preserve")
  let target = root + "/" + older
  assert_eq(prune_reports(root, 1, false), [target])
  assert_true(@fs.exists(target))
  assert_eq(prune_reports(root, 1, true), [target])
  assert_false(@fs.exists(target))
  assert_true(@fs.exists(root + "/" + newer + "/report.json"))
  assert_true(@fs.exists(root + "/" + foreign + "/unmanaged.txt"))
}

///|
test "JUnit export escapes identifiers and diagnostic text" {
  let report : Json = {
    "version": 1,
    "run_id": "a&b",
    "success": false,
    "failure": { "phase": "scenario", "message": "value < 0" },
  }
  let xml = junit_report(report)
  assert_true(xml.contains("a&amp;b"))
  assert_true(xml.contains("value &lt; 0"))
  assert_true(xml.contains("failures=\"1\""))
}

///|
test "scenario lists keep arguments literal and reject empty commands" {
  let parsed = parse_scenarios(
    @json.parse("[[\"demo\",\"with spaces\",\"*\"],[\"other\"]]"),
  )
  assert_eq(parsed, [["demo", "with spaces", "*"], ["other"]])
  let rejected = try {
    ignore(parse_scenarios(@json.parse("[[]]")))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
test "batch commands accept the same environment options as single commands" {
  let options = run_options(
    [
      "--inherit-env", "PATH,SYSTEMROOT", "--scenarios", "commands.json", "--redact-env",
      "",
    ][:],
  )
  assert_true(options.scenario is Batch("commands.json"))
  assert_eq(options.allowlist, Some(["PATH", "SYSTEMROOT"]))
  assert_eq(options.secrets, [])
  for
    args in [
      ["--scenarios", "one.json", "--", "fixture"],
      ["--scenarios", "one.json", "--scenarios", "two.json"],
      ["--redact-env", "A,,B"],
    ] {
    let rejected = try {
      ignore(run_options(args[:]))
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
  }
}

///|
test "comparison highlights success and failure phase changes" {
  let before : Json = { "version": 1, "run_id": "before", "success": true }
  let after : Json = {
    "version": 1,
    "run_id": "after",
    "success": false,
    "failure": { "phase": "scenario" },
  }
  assert_true(
    compare_reports(before, after)
    is {
      "before_run_id": "before",
      "after_run_id": "after",
      "changes": {
        "success": { "before": true, "after": false, .. },
        "failure": { "before": Null, "after": { "phase": "scenario", .. }, .. },
        ..
      },
      ..
    },
  )
}
