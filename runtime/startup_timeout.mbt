///|
/// Only active startup attempts can time out. Services queued for a slot
/// remain not_started even when a different service exhausts the budget.
fn startup_timeout(
  graph : @harness.Graph,
  events : Array[Event],
  active? : String,
) -> Failure {
  let waiting : Map[String, Bool] = Map([])
  for event in events {
    if event.service is Some(name) {
      match event.event {
        "service_starting" => waiting[name] = true
        "service_ready" => waiting[name] = false
        _ => ()
      }
    }
  }
  if active is Some(name) {
    waiting[name] = true
  }
  let roots = []
  let affected = []
  for name in graph.startup_order() {
    if waiting.get(name) == Some(true) {
      roots.push(name)
      record(events, "startup_timed_out", service=name)
    } else if graph
      .dependencies(name)
      .unwrap_or([])
      .any(parent => waiting.get(parent) == Some(true)) {
      waiting[name] = true
      affected.push(name)
    }
  }
  {
    phase: "startup",
    service: if roots is [only] {
      Some(only)
    } else {
      None
    },
    message: "session startup deadline exceeded",
    exit_code: None,
    probe: None,
    affected,
  }
}
