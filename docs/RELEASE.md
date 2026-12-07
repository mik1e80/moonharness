# Release history and verification

## v0.2.0 candidate

This branch keeps the v0.2.0 runtime improvements and uses the same distribution gate as v0.1.1. The previous v0.2.0 binary artifact was withdrawn. Use the audited candidate workflow for this branch to obtain the replacement tarball, source ZIP and checksums.

## v0.1.1 license remediation

This patch updates the redistribution materials and release workflow on the v0.1 line. The release workflow uses the pinned MoonBit and Async snapshots, checks the license inventory, builds and smoke-tests the optimized Linux executable, and verifies the contents of both archives after extraction.

The workflow artifact `moonharness-linux-x86_64-audited` contains the complete Linux tarball, the Mooncakes source ZIP and SHA256SUMS. Publish from the reviewed tag after the functional and distribution workflows pass for that tag. Run `sha256sum -c SHA256SUMS` after downloading the assets. The tarball includes BUILD_INFO.json and SBOM.spdx.json alongside all license texts.

To publish the source to Mooncakes, check out the reviewed tag, confirm the `mik1e80` identity with `moon whoami`, then run `moon publish --dry-run` and `moon publish`. Verify the published source in a separate project with `moon add mik1e80/moonharness@0.1.1`.

## v0.1.0 historical publication

The historical [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) still provides the source archive and the historical checksum file. The Linux tarball was withdrawn on 2026-12-06 after its missing third-party notices were verified. The [Mooncakes source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0) is still available.

See the [audit record](COMPLIANCE_AUDIT.md) for the withdrawn digest and source inspection.
