///|
/// Ordered transition, with a wall-clock timestamp in milliseconds.
pub(all) struct Event {
  sequence : Int32
  timestamp_ms : UInt64
  event : String
  service : String?
  detail : String?
}

///|
pub(all) struct Failure {
  phase : String
  service : String?
  message : String
  exit_code : Int32?
  affected : Array[String]
}

///|
pub(all) struct RunReport {
  version : Int32
  run_id : String
  success : Bool
  failure : Failure?
  events : Array[Event]
  scenario_exit_code : Int32?
}

///|
fn record(
  events : Array[Event],
  event : String,
  service? : String,
  detail? : String,
) -> Unit {
  events.push({
    sequence: events.length(),
    timestamp_ms: @env.now(),
    event,
    service,
    detail,
  })
}

///|
fn service_failure(
  graph : @harness.Graph,
  service : String,
  phase : String,
  message : String,
  exit_code? : Int32,
) -> Failure {
  {
    phase,
    service: Some(service),
    message,
    exit_code,
    affected: graph.affected(service).unwrap_or([]),
  }
}

///|
fn session_failure(
  phase : String,
  message : String,
  exit_code? : Int32,
) -> Failure {
  { phase, service: None, message, exit_code, affected: [], }
}

///|
pub extend Event with ToJson::{to_json}

///|
pub extend Failure with ToJson::{to_json}

///|
pub extend RunReport with ToJson::{to_json}

///|
fn[T : ToJson] json_optional(
  fields : Map[String, Json],
  key : String,
  value : T?,
) -> Unit {
  if value is Some(value) {
    fields[key] = Json(value)
  }
}

///|
pub impl ToJson for Event with fn to_json(self) {
  let fields : Map[String, Json] = {
    "sequence": Json(self.sequence),
    "timestamp_ms": Json(self.timestamp_ms.to_string()),
    "event": Json(self.event),
  }
  json_optional(fields, "service", self.service)
  json_optional(fields, "detail", self.detail)
  Json::object(fields)
}

///|
pub impl ToJson for Failure with fn to_json(self) {
  let fields : Map[String, Json] = {
    "phase": Json(self.phase),
    "message": Json(self.message),
    "affected": Json(self.affected),
  }
  json_optional(fields, "service", self.service)
  json_optional(fields, "exit_code", self.exit_code)
  Json::object(fields)
}

///|
pub impl ToJson for RunReport with fn to_json(self) {
  let fields : Map[String, Json] = {
    "version": Json(self.version),
    "run_id": Json(self.run_id),
    "success": Json(self.success),
    "events": Json(self.events),
  }
  let cleanup_errors = self.events.filter(fn(event) {
    event.event == "cleanup_failed" || event.event == "fixture_cleanup_failed"
  })
  let artifact_errors = self.events.filter(fn(event) {
    event.event == "log_capture" &&
    (
      event.detail == Some("write_error") ||
      event.detail == Some("drain_timeout")
    )
  })
  fields["execution_success"] = Json(
    match self.failure {
      None => true
      Some(failure) => failure.phase == "cleanup"
    },
  )
  fields["cleanup_success"] = Json(cleanup_errors.is_empty())
  fields["cleanup_errors"] = Json(cleanup_errors)
  fields["artifact_errors"] = Json(artifact_errors)
  let readiness = self.events.filter_map(event => {
    if event.event == "readiness_failed" && event.detail is Some(detail) {
      Some(@json.parse(detail)) catch {
        _ => None
      }
    } else {
      None
    }
  })
  fields["readiness_diagnostics"] = Json(readiness)
  json_optional(fields, "failure", self.failure)
  json_optional(fields, "scenario_exit_code", self.scenario_exit_code)
  Json::object(fields)
}
