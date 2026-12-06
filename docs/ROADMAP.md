# Roadmap

## v0.1

The v0.1.0 release covers strict local configuration, stable DAG scheduling, TCP and HTTP readiness, external scenarios, bounded logs, per-run fixtures and diagnostic artifacts. Linux CLI cleanup covers its process groups and adopted members. The cross-platform test scenario uses Auth, Storage and API in separate processes.

## Follow-up

- Broaden platform validation and assess additional process-tree containment mechanisms.
- Add scenario composition or assertion APIs only where real consumers need them.

See the [release record](RELEASE.md) for downloads and verification.

## v0.2 reliability work

- Implemented unified typed configuration validation, duplicate readiness endpoint rejection, listener preflight, optional HTTP run identity and probe diagnostics.
- Implemented independent execution, cleanup and log reporting, continued draining after log write failure, report schema and latest-report ordering.
- Dynamic HTTP readiness uses service-owned sockets and per-session port announcements. The fixed-port preflight checks for existing listeners without reserving the socket.
- Process shutdown and log capture share session-wide budgets. Focused CI covers Linux and Windows with a fixed MoonBit toolchain and exercises concurrent dynamic-port sessions.
- Linux cleanup signals groups by stable pidfd when the kernel supports process-group signaling. The fallback rejects a visible replacement leader and still has a lookup-to-signal race. Linux CI is required to verify both cleanup paths.
