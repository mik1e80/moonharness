///|
async fn read_report_file(path : String) -> Json {
  let path = if path == "--latest" { latest_report() } else { path }
  @json.parse(@fs.read_file(path).text())
}

///|
fn compare_reports(before : Json, after : Json) -> Json raise {
  guard before is Object(left) &&
    after is Object(right) &&
    left.get("version") is Some(Number(1, ..)) &&
    right.get("version") is Some(Number(1, ..)) &&
    left.get("run_id") is Some(String(before_id)) &&
    right.get("run_id") is Some(String(after_id)) else {
    fail("expected two MoonHarness version 1 reports")
  }
  let changes = Map([])
  for
    key in [
      "success", "failure", "scenario_exit_code", "execution_success", "cleanup_success",
    ] {
    let a = left.get(key).unwrap_or(Json::null())
    let b = right.get(key).unwrap_or(Json::null())
    if a != b {
      let change : Json = { "before": a, "after": b }
      changes[key] = change
    }
  }
  {
    "before_run_id": Json(before_id),
    "after_run_id": Json(after_id),
    "changes": Json::object(changes),
  }
}
