///|
/// Ordered transition, with a wall-clock timestamp in milliseconds.
pub(all) struct Event {
  sequence : Int32
  timestamp_ms : UInt64
  event : String
  service : String?
  detail : String?
} derive(ToJson)

///|
pub(all) struct Failure {
  phase : String
  service : String?
  message : String
  exit_code : Int32?
  affected : Array[String]
} derive(ToJson)

///|
pub(all) struct RunReport {
  version : Int32
  run_id : String
  success : Bool
  failure : Failure?
  events : Array[Event]
  scenario_exit_code : Int32?
} derive(ToJson)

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
