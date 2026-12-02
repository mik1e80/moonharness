# Roadmap

## v0.1

The v0.1.0 release covers strict local configuration, stable DAG scheduling, TCP and HTTP readiness, external scenarios, bounded logs, per-run fixtures and diagnostic artifacts. Linux CLI cleanup covers its process groups and adopted members. The cross-platform test scenario uses Auth, Storage and API in separate processes.

## Follow-up

- Evaluate allocation of dynamic ports without introducing a probe race.
- Broaden platform validation and assess additional process-tree containment mechanisms.
- Add scenario composition or assertion APIs only where real consumers need them.

See the [release record](RELEASE.md) for downloads and verification.
