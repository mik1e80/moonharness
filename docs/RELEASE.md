# Release history and verification

## v0.1.1 published

This patch updates the redistribution materials and release workflow on the v0.1 line. The release workflow uses the pinned MoonBit and Async snapshots, checks the license inventory, builds and smoke-tests the optimized Linux executable, and verifies the contents of both archives after extraction.

The [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.1) contains the audited Linux tarball, source ZIP and SHA256SUMS. All three public assets were downloaded again and matched the [tag CI](https://github.com/mik1e80/moonharness/actions/runs/47735517768) outputs. Run `sha256sum -c SHA256SUMS` after downloading the assets. The tarball includes BUILD_INFO.json and SBOM.spdx.json alongside all license texts.

The [Mooncakes v0.1.1 source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) was installed by exact version and imported successfully in a separate MoonBit project. See the [audit record](COMPLIANCE_AUDIT.md) for post-publication evidence.

## v0.1.0 historical publication

The historical [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) still provides the source archive and the historical checksum file. The Linux tarball was withdrawn on 2026-12-06 after its missing third-party notices were verified. The [Mooncakes source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0) is still available.

See the [audit record](COMPLIANCE_AUDIT.md) for the withdrawn digest and source inspection.
