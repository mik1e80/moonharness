///|
fn service_events(report : RunReport) -> Map[String, Array[Event]] {
  let result : Map[String, Array[Event]] = Map([])
  for event in report.events {
    if event.service is Some(name) {
      if result.get(name) is Some(events) {
        events.push(event)
      } else {
        result[name] = [event]
      }
    }
  }
  result
}

///|
async fn Session::service_snapshot(self : Session, report : RunReport) -> Json {
  let by_name = service_events(report)
  let services : Array[Json] = []
  for index, service in self.config.services {
    let events = by_name.get(service.name).unwrap_or([])
    let fields : Map[String, Json] = {
      "name": Json(service.name),
      "depends_on": Json(service.depends_on),
    }
    if self.traces[index].fields.contains("kind") {
      fields["probe"] = Json::object(self.traces[index].fields)
    }
    let mut status = "not_started"
    let mut last_transition : UInt64? = None
    for event in events {
      match event.event {
        "service_starting" => status = "starting"
        "service_started" => status = "started"
        "service_ready" => status = "ready"
        "service_blocked" => status = "blocked"
        "service_affected" => fields["affected"] = Json(true)
        "stopped" => {
          status = "stopped"
          if event.detail is Some(detail) {
            fields["stop_exit_code"] = Json(@string.parse_int(detail))
          }
        }
        "cleanup_failed" => {
          status = "cleanup_failed"
          json_optional(fields, "cleanup_error", event.detail)
        }
        "log_capture" => {
          json_optional(fields, "log_capture", event.detail)
          continue
        }
        _ => continue
      }
      last_transition = Some(event.timestamp_ms)
    }
    if report.failure is Some(cause) && cause.service == Some(service.name) {
      fields["failure"] = Json(cause)
      if status != "cleanup_failed" {
        status = if cause.phase == "readiness" ||
          cause.message == "startup deadline exceeded" {
          "timed_out"
        } else {
          "failed"
        }
      }
    }
    if events.any(event => event.event == "startup_timed_out") {
      fields["startup_timed_out"] = Json(true)
      if status != "cleanup_failed" {
        status = "timed_out"
      }
    }
    if self.children[index] is Some(child) {
      fields["pid"] = Json(child.process.pid)
      fields["logs"] = child.logs()
    }
    if last_transition is Some(timestamp) {
      fields["last_transition_ms"] = Json(timestamp.to_string())
    }
    for stream in ["stdout", "stderr"] {
      let filename = "service-\{service.name}.\{stream}.log"
      let kind = Some(
        @fs.kind(self.directory + "/" + filename, follow_symlink=false),
      ) catch {
        _ => None
      }
      if kind is Some(Regular) {
        fields[stream + "_log"] = Json(filename)
      }
    }
    fields["status"] = Json(status)
    services.push(Json::object(fields))
  }
  {
    "version": Json(report.version),
    "run_id": Json(report.run_id),
    "services": Json(services),
  }
}

///|
async fn publish_artifact(
  directory : String,
  filename : String,
  contents : String,
) -> String {
  let path = "\{directory}/\{filename}"
  let temporary = path + ".tmp"
  @fs.write_file(temporary, contents, create_mode=CreateNew, permission=0o600)
  @fs.rename(temporary, path)
  path
}

///|
async fn Session::publish(self : Session, report : RunReport) -> String {
  let lines = StringBuilder()
  for event in report.events {
    let json = event.to_json()
    guard json is Object(fields) else {
      fail("event must serialize as an object")
    }
    fields["run_id"] = Json(report.run_id)
    lines.write_string(Json::object(fields).stringify())
    lines.write_char('\n')
  }
  ignore(publish_artifact(self.directory, "events.jsonl", lines.to_string()))
  ignore(
    publish_artifact(
      self.directory,
      "services.json",
      self.service_snapshot(report).stringify(),
    ),
  )
  // The report is the completion marker selected by report --latest.
  publish_artifact(self.directory, "report.json", report.to_json().stringify())
}
