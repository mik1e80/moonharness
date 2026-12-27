///|
const ReportLimit = 16_777_216

///|
fn is_int32(value : Json?) -> Bool {
  match value {
    Some(Number(n, ..)) =>
      n >= -2147483648.0 && n <= 2147483647.0 && n == n.to_int().to_double()
    _ => false
  }
}

///|
fn is_nonnegative_int(value : Json?) -> Bool {
  match value {
    Some(Number(n, ..)) =>
      n >= 0.0 && n <= 9007199254740991.0 && n == n.to_int64().to_double()
    _ => false
  }
}

///|
fn optional_string(fields : Map[String, Json], key : String) -> Bool {
  match fields.get(key) {
    None | Some(String(_)) => true
    _ => false
  }
}

///|
fn optional_integer(fields : Map[String, Json], key : String) -> Bool {
  !fields.contains(key) || is_int32(fields.get(key))
}

///|
fn valid_timestamp(value : Json?) -> Bool {
  guard value is Some(String(raw)) else { return false }
  let parsed = @string.parse_uint64(raw, radix=10) catch { _ => return false }
  parsed.to_string() == raw
}

///|
fn valid_probe(value : Json) -> Bool {
  guard value is Object(fields) &&
    fields.get("kind") is Some(String("tcp" | "http")) &&
    fields.get("endpoint") is Some(String(endpoint)) &&
    !endpoint.is_empty() &&
    is_nonnegative_int(fields.get("elapsed_ms")) else {
    return false
  }
  optional_string(fields, "last_error") &&
  ["port", "expected_status", "actual_status"].all(key => {
    optional_integer(fields, key)
  }) &&
  ["attempts", "elapsed_ms"].all(key => {
    !fields.contains(key) || is_nonnegative_int(fields.get(key))
  })
}

///|
fn valid_stream(value : Json?) -> Bool {
  guard value is Some(Object(fields)) else { return false }
  is_nonnegative_int(fields.get("written_bytes")) &&
  is_nonnegative_int(fields.get("discarded_bytes")) &&
  fields.get("truncated") is Some(True | False) &&
  fields.get("drained") is Some(True | False) &&
  optional_string(fields, "error")
}

///|
fn valid_scenario(value : Json) -> Bool {
  guard value is Object(fields) &&
    fields.get("status") is Some(String(status)) &&
    [
      "not_requested", "not_started", "passed", "failed", "timed_out", "cancelled",
      "spawn_failed", "unknown",
    ].contains(status) else {
    return false
  }
  guard fields.get("exit_code") is Some(Null) ||
    is_int32(fields.get("exit_code")) else {
    return false
  }
  guard ["reason", "service", "stdout_log", "stderr_log"].all(key => {
      optional_string(fields, key)
    }) &&
    optional_integer(fields, "stop_exit_code") else {
    return false
  }
  match fields.get("logs") {
    None => true
    Some(Object(logs)) =>
      valid_stream(logs.get("stdout")) && valid_stream(logs.get("stderr"))
    _ => false
  }
}

///|
fn valid_failure(fields : Map[String, Json]) -> Bool {
  guard fields.get("phase") is Some(String(phase)) &&
    !phase.is_empty() &&
    fields.get("message") is Some(String(message)) &&
    !message.is_empty() &&
    fields.get("affected") is Some(Array(affected)) &&
    affected.all(item => item is String(s) && !s.is_empty()) &&
    optional_string(fields, "service") &&
    optional_integer(fields, "exit_code") else {
    return false
  }
  match fields.get("probe") {
    None => true
    Some(probe) => valid_probe(probe)
  }
}

///|
fn valid_report(value : Json) -> Bool {
  guard value is Object(fields) &&
    fields.get("version") is Some(Number(1.0, ..)) &&
    fields.get("run_id") is Some(String(id)) &&
    !id.is_empty() &&
    fields.get("events") is Some(Array(events)) &&
    optional_integer(fields, "scenario_exit_code") else {
    return false
  }
  // Older v1 reports legitimately omit the development scenario object.
  if fields.get("scenario") is Some(scenario) && !valid_scenario(scenario) {
    return false
  }
  guard events.length() >= 2 else { return false }
  for i, item in events {
    guard item is Object(event) &&
      event.get("sequence") is Some(Number(n, ..)) &&
      n == i.to_double() &&
      valid_timestamp(event.get("timestamp_ms")) &&
      event.get("event") is Some(String(name)) &&
      !name.is_empty() &&
      optional_string(event, "service") &&
      optional_string(event, "detail") else {
      return false
    }
    if (i == 0 && name != "session_started") ||
      (i == events.length() - 1 && name != "session_finished") ||
      (i > 0 && name == "session_started") ||
      (i < events.length() - 1 && name == "session_finished") {
      return false
    }
  }
  match (fields.get("success"), fields.get("failure")) {
    (Some(True), None) => true
    (Some(False), Some(Object(f))) => valid_failure(f)
    _ => false
  }
}

///|
#borrow(wide, path, data)
extern "c" fn read_report_raw(
  wide : String,
  path : Bytes,
  data : FixedArray[Byte],
  expected_size : Int32,
) -> Int32 = "mh_read_report"

///|
async fn read_report(path : String) -> String {
  let shown = display_path(path)
  guard !path.contains("\u0000") else { raise CliError("invalid report path") }
  let kind = @fs.kind(path, follow_symlink=false) catch {
    error => {
      if @async.is_being_cancelled() {
        raise error
      }
      raise CliError("cannot read report: \{shown}")
    }
  }
  guard kind is Regular else {
    raise CliError("report must be a regular local file: \{shown}")
  }
  let size = @fs.file_size(path) catch {
    error => {
      if @async.is_being_cancelled() {
        raise error
      }
      raise CliError("cannot read report: \{shown}")
    }
  }
  guard size >= 0L && size <= ReportLimit.to_int64() else {
    raise CliError("report exceeds 16 MiB: \{shown}")
  }
  let data = FixedArray::make(size.to_int(), b'\x00')
  // The platform helper opens without following the final link, verifies the
  // opened object and reads at most the preflight size plus one EOF check.
  // POSIX uses O_NONBLOCK, so replacing the path with a FIFO cannot hang open.
  let terminated = path + "\u0000"
  let count = read_report_raw(
    terminated,
    @utf8.encode(terminated),
    data,
    size.to_int(),
  )
  guard count == size.to_int() else {
    raise CliError("cannot read report: \{shown}")
  }
  let input = @utf8.decode(Bytes::from_array(data[:])) catch {
    _ => raise CliError("invalid or unsupported MoonHarness report: \{shown}")
  }
  let parsed = @json.parse(input, reject_duplicate_keys=true) catch {
    _ => Json::null()
  }
  guard valid_report(parsed) else {
    raise CliError("invalid or unsupported MoonHarness report: \{shown}")
  }
  input
}
