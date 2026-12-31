# Changelog

## Unreleased (0.1.7)

- Apply bounded no-final-link configuration reads to close a FIFO replacement hang.
- Add a reproducible proposal generator with open-font provenance (Noto CJK, OFL-1.1).
- Preserve the registry publication record of 0.1.6 and distinguish it from this candidate.
- Validate known typed fields of completed v1 reports (including timestamps, failure and scenario data); reject malformed latest results with exit code 2. Older v1 reports without the new scenario object remain readable.
- Restrict report inputs to regular local files of at most 16 MiB, recheck the opened file, and reject final symlinks, FIFOs and size changes.

## [0.1.6](https://mooncakes.io/docs/mik1e80/moonharness%400.1.6)

Published 2026-12-31 from source commit dd92f5b1; not the later 0.1.7 fixes.
- Require moonc 1.0.0-rc3 or later. Pin RC3 archives across CI and refresh the Core notices, native runtime evidence and generated interfaces.
- Expand the consumer example and public-record migration notes.

- Record readiness diagnostics, scenario outcomes, per-stream byte counts and capture errors.
- Accept service-published TCP/HTTP ports and pass dependency ports to consumers.
- Manage macOS process groups using the system Perl POSIX launcher and check descendants in CI.

- Report missing or inaccessible configuration files with their quoted paths and exit code 2.
- Verify Windows child ownership and exit state before assigning jobs.
- Pin fixture directories before startup and reject unsafe traversal during cleanup.

## [0.1.5](https://github.com/mik1e80/moonharness/releases/tag/v0.1.5)

- Reject duplicate JSON keys, including escaped equivalents, and explain fixed readiness endpoint conflicts.
- Derive the CLI version from `moon.mod`. Print concise validation errors and consistent Windows report paths.
- Manage Windows descendants with Job Objects. Report the failing Win32 operation and numeric error code when setup fails.
- Test concurrent cold starts, working directories, scheduling and sidecar failures. Keep test listeners bound while fixtures publish their ports.
- Run native checks on macOS and Windows. Cover Windows descendant cleanup, Wasm GC graph tests, generated file consistency and 100 lifecycle rounds.
- Verify the native runtime source digest during packaging and record the matching public source URL and Git blob in `BUILD_INFO.json`.

## [0.1.4](https://github.com/mik1e80/moonharness/releases/tag/v0.1.4) · [Mooncakes](https://mooncakes.io/docs/mik1e80/moonharness@0.1.4)

- Support slower HTTP responses, retry stalled probes within the shared deadline and connect directly to IPv6 loopback.
- Use probe completion time for startup decisions and isolate cold-start artifact tests.
- Add --version, lexical path ordering for tied report timestamps and a two-build archive comparison.

## [0.1.3](https://github.com/mik1e80/moonharness/releases/tag/v0.1.3)

- Diagnose outstanding startup attempts, blocked descendants and queued services on global timeout.
- Validate typed inputs before starting a session, reject duplicate fixed endpoints and snapshot mutable arguments.
- Keep draining process pipes after a log write error.
- Check reviewed license metadata and notices and include both SHA1 and SHA256 file checksums in the SPDX document.

## 0.1.2

- Select the most recently modified completed report for `report --latest`. Ignore incomplete runs and break timestamp ties by descending path.
- Cover report selection in native CI and replace withdrawn download links in the acceptance guide.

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
