///|
async fn owned_report_files(path : String) -> Array[String]? {
  let document = @json.parse(@fs.read_file(path).text()) catch {
    _ => return None
  }
  let parts = path.split("/").to_array()
  guard parts is [.., name, "report.json"] &&
    name.split("-").count() == 13 &&
    name.to_owned().to_array().all(c => c == '-' || (c >= '0' && c <= '9')) &&
    document
    is {
      "version": Number(1, ..),
      "run_id": String(id),
      "events": Array(events),
      ..
    } &&
    name.to_owned() == id &&
    events.last() is Some({ "event": "session_finished", .. }) else {
    return None
  }
  let directory = path[:path.length() - "/report.json".length()].to_owned()
  let names = @fs.readdir(directory, include_hidden=true)
  for artifact in names {
    let known = artifact == "report.json" ||
      artifact == "events.jsonl" ||
      artifact == "services.json" ||
      artifact == "scenario.stdout.log" ||
      artifact == "scenario.stderr.log" ||
      (
        artifact.has_prefix("service-") &&
        (
          artifact.has_suffix(".stdout.log") ||
          artifact.has_suffix(".stderr.log")
        )
      )
    guard known &&
      @fs.kind(directory + "/" + artifact, follow_symlink=false) is Regular else {
      return None
    }
  }
  Some(names)
}

///|
async fn prune_reports(
  root : String,
  keep : Int32,
  apply : Bool,
) -> Array[String] {
  guard keep >= 0 else { fail("--keep must be nonnegative") }
  guard @fs.kind(root, follow_symlink=false) is Directory else {
    fail("run output root must be a directory")
  }
  let mut retained = 0
  let candidates = []
  for (path, _, _) in report_entries(root) {
    guard owned_report_files(path) is Some(files) else { continue }
    if retained < keep {
      retained += 1
      continue
    }
    let directory = path[:path.length() - "/report.json".length()].to_owned()
    candidates.push(directory)
    if apply {
      for file in files {
        if file != "report.json" {
          @fs.remove(directory + "/" + file)
        }
      }
      @fs.remove(path)
      @fs.rmdir(directory)
    }
  }
  candidates
}
