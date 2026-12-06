# MoonBit API

The root package exposes parse_config, Config, Service and Graph. Parse UTF-8 JSON, pass config.services to Graph::build, then use layers, startup_order, shutdown_order, dependencies or affected to inspect the plan. ConfigError includes the invalid field path or the dependency cycle.

The native runtime package exposes run(config, command), returning RunReport and the absolute report.json path. An empty command starts the services, waits for readiness, and tears down. A nonempty command is an executable plus its argument vector. Runtime failures are represented in RunReport; directory setup and publication errors raise. output_root selects the artifact folder. Set reap_orphans only in a dedicated Linux process. Linux uses a pidfd for process-group signaling when supported by the kernel. The compatibility path uses numeric groups with a live replacement-leader check. [Linux pidfd documentation](https://man7.org/linux/man-pages/man2/pidfd_send_signal.2.html)

RunReport.events is the ordered session timeline. The same timeline is available as events.jsonl with an explicit run_id on each line. services.json contains one row per configured service, ordered as declared, including any terminal state, started PID, log paths and diagnostic metadata. report.json is committed last and marks the completed artifact set.

The managed programs receive MOONHARNESS_FIXTURE_DIR. Use it for temporary inputs or outputs shared among services and the scenario. Each service also receives MOONHARNESS_READY_PORT_FILE for its optional dynamic port announcement. The runtime removes the fixture directory after shutdown. Durable diagnostics can be written to captured output.

Process shutdown shares one graceful deadline in reverse dependency order. The runtime then uses a shared two-second forced-reap deadline and a shared 500 ms log-drain window. Fixture removal and report publication run afterward. Each stream retains up to 1 MiB, reduced evenly for sessions whose configured streams would exceed a combined 64 MiB. Output above the limit continues draining.
Typed configurations can use Config::validate to obtain a checked Graph. The runtime validates its own snapshot before creating the run directory. The CLI report --latest selects the completed report with the newest file modification time, using directory name as a tie breaker.

The [report schema](report.schema.json) describes report.json. Version 1 reports retain success and the primary failure, and new reports also expose execution_success, cleanup_success, cleanup_errors and artifact_errors. The services.json snapshot retains status and adds execution_status, cleanup_status and log_status. Artifact publication errors still raise; such runs may have no report.json.
