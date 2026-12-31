# MoonBit API

The root package exposes parse_config, Config, Service and Graph. Parse UTF-8 JSON, pass config.services to Graph::build, then use layers, startup_order, shutdown_order, dependencies or affected to inspect the plan. ConfigError includes the invalid field path or the dependency cycle.

The native runtime package exposes run(config, command), returning RunReport and the absolute report.json path. An empty command starts the services, waits for readiness, and tears down. A nonempty command is an executable plus its argument vector. Runtime failures are represented in RunReport; directory setup and publication errors raise. output_root selects the artifact folder. Set reap_orphans only in a dedicated Linux process.

RunReport.events is the ordered session timeline. The same timeline is available as events.jsonl with an explicit run_id on each line. services.json contains one row per configured service, ordered as declared, including any terminal state, started PID, log paths and diagnostic metadata. report.json is committed last and marks the completed artifact set.

The managed programs receive MOONHARNESS_FIXTURE_DIR. Use it for temporary inputs or outputs shared among services and the scenario. The runtime removes that directory after the children stop; write durable diagnostic data to captured output.

## Startup deadlines

If the global startup deadline expires, each outstanding startup attempt gets a `startup_timed_out` event and a flag in services.json. A single outstanding service is named in failure.service. Multiple simultaneous attempts have no unique root. The affected list includes their transitive dependents once in plan order. Independent services waiting for a slot remain not_started. Cleanup errors take precedence over the timed_out status.

The embedded runtime snapshots service arguments and dependencies, validates typed configurations and rejects empty scenario executables and NUL arguments before creating a session. Fixed readiness endpoints must be unique.

## 0.1.6 API and 0.1.7 hardening

The JSON report stays at version 1. Consumers reading older files should allow missing additions. MoonBit callers constructing public records must supply the new fields `Failure.probe : Json?` and `RunReport.scenario : Json`.

- Readiness failures include a probe object with kind, endpoint, elapsed_ms, attempts and the last completed failure when available. HTTP status mismatches include expected_status and actual_status. See services.json for each active probe at a global deadline.
- The scenario status is not_requested, not_started, passed, failed, timed_out, cancelled or spawn_failed. A cancelled scenario can identify an interrupted session or dependency_crashed with the service name. exit_code is null without a natural exit. stop_exit_code records the observed cleanup result separately. The legacy scenario_exit_code still describes natural exits.
- Started scenarios include stdout_log, stderr_log and logs. Each service row also reports logs. Both stdout and stderr record written_bytes, discarded_bytes, truncated, drained and an optional error. A failed drain can leave partial counts.
- The v0.1.7 candidate CLI checks the v1 envelope, ordered timeline and known typed fields for explicit files and the newest completion marker. Timestamps are canonical decimal UInt64 strings; affected services are nonempty strings; scenario, probe and log records are checked when present. Older v1 reports may omit the development scenario object and new additions; unknown additional fields remain allowed. Only regular local files (no final-component symbolic links) of at most 16 MiB are accepted; the opened object is rechecked and reads reject size changes. Corruption returns 2 without printing an older run. A valid report of a failed run is still readable with exit 0.

## Minimal independent consumer

Install the version you intend to evaluate. The public registry currently documents
0.1.6; the unpublished 0.1.7 candidate must be imported from its reviewed source checkout
using the workspace instructions in the README.

In the consumer's `cmd/smoke/moon.pkg`:

```moonbit
import {
  "mik1e80/moonharness" @harness,
}
pkgtype(kind: "executable")
```

In `cmd/smoke/main.mbt`:

```moonbit
fn main {
  let input = #|{"version":1,"services":[{"name":"api","program":"x","depends_on":["db"]},{"name":"db","program":"x"}]}
  let config = @harness.parse_config(input) catch { _ => abort("parse failed") }
  let graph = config.validate() catch { _ => abort("validate failed") }
  assert_eq(graph.layers(), [["db"], ["api"]]) catch { _ => abort("bad layers") }
  assert_eq(graph.shutdown_order(), ["api", "db"]) catch { _ => abort("bad shutdown") }
  println("PASS independent consumer")
}
```

Run `moon check --target native --deny-warn` and
`moon run --target native cmd/smoke`. These inspect a plan, not the executable
named "x". In 0.1.6, callers constructing an old Failure record add
`probe: None` when no probe is involved; callers constructing an old RunReport
add `scenario: { "status": "not_requested", "exit_code": null }` when no
scenario runs. This is a source migration; the JSON v1 reader accepts older
reports omitting these newly added fields.
