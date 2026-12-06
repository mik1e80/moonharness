# Roadmap

## v0.1

The v0.1.0 release covers strict local configuration, stable DAG scheduling, TCP and HTTP readiness, external scenarios, bounded logs, per-run fixtures and diagnostic artifacts. Linux CLI cleanup covers its process groups and adopted members. The cross-platform test scenario uses Auth, Storage and API in separate processes.

## Follow-up

- Broaden platform validation and assess additional process-tree containment mechanisms.
- The configuration format remains at version 1. Embedded applications can supply custom readiness callbacks without changing the serialized configuration.

See the [release record](RELEASE.md) for downloads and verification.

## v0.2 reliability work

- Implemented unified typed configuration validation, duplicate readiness endpoint rejection, listener preflight, optional HTTP run identity and probe diagnostics.
- Implemented independent execution, cleanup and log reporting, continued draining after log write failure, report schema and latest-report ordering.
- Dynamic HTTP readiness uses service-owned sockets and per-session port announcements. The fixed-port preflight checks for existing listeners without reserving the socket.
- Process shutdown and log capture share session-wide budgets. Focused CI covers Linux and Windows with a fixed MoonBit toolchain and exercises concurrent dynamic-port sessions.
- Linux cleanup signals groups by stable pidfd when supported. The compatibility path rejects a visible replacement leader and retains a lookup-to-signal race.
- Startup and scenario scheduling wake on readiness and process-exit events. Services in the same reverse dependency layer can shut down in parallel. The spawn gate checks the latest observed process state, with an operating-system scheduling window after the check.
- The CLI supports environment allowlists, literal log redaction, multiple isolated scenarios, JUnit export, report comparison and opt-in history pruning.
