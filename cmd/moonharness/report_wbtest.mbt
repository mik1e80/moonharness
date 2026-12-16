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
