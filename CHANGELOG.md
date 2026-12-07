# Changelog

## 0.2.0

- Validate typed and JSON configuration through the same entry point.
- Detect occupied readiness endpoints and support session-identified HTTP readiness with kernel-assigned ports.
- Wake scheduling on readiness and process-exit events. Shut down independent services in parallel within each reverse dependency layer.
- Share shutdown and log budgets across each run. Use stable process-group signaling on supported Linux kernels.
- Publish individual execution, cleanup and log outcomes alongside structured readiness diagnostics and dependency paths.
- Run scenario lists, export JUnit, compare reports and prune completed runs explicitly.
- Restrict inherited environment variables, redact literal log values and support custom readiness checks in embedded sessions.
- Verify native integration and packaging with a pinned MoonBit toolchain on GitHub Actions.

## 0.1.1

- Add the complete upstream notices, including Go BSD-3-Clause, to release and module archives.
- Verify the resolved toolchain, license hashes, Linux links, SBOM and final archives before upload.
- Withdraw the original v0.1.0 Linux binary and older incomplete CI candidate archives.

## [0.1.0](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0)

- Versioned JSON configuration and stable dependency planning.
- Bounded startup, TCP and HTTP probes, failure propagation, and reverse teardown.
- Native CLI, capped logs and JSON reports.
- Linux group teardown for service and scenario descendants, including timeout, crash and interruption.
- Per-run fixture data directory, JSONL events and service snapshots.
- Three-service example, targeted I/O fault cases and 100-round lifecycle verification.
