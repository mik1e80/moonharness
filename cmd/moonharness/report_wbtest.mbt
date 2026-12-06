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
