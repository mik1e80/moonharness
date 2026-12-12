# Release history and verification

## v0.1.2 on GitHub

The [release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.2) uses commit [`5c76984`](https://github.com/mik1e80/moonharness/commit/5c7698475be011141404f1092ebaa75b1ece42ac). Both the [functional checks](https://github.com/mik1e80/moonharness/actions/runs/49003605206) and [packaging checks](https://github.com/mik1e80/moonharness/actions/runs/49003605150) passed. Each public download matched its tag build. The extracted Linux and source archives each passed all ten license file checks. The Linux BUILD_INFO.json matched the tag commit and executable digest.

| File | SHA-256 |
| --- | --- |
| [Linux x86-64](https://github.com/mik1e80/moonharness/releases/download/v0.1.2/moonharness-v0.1.2-linux-x86_64.tar.gz) | `8aeae7cc90cb979ea30fda0bd2c9619411777d5401c897a3e2be0f326d0de6a9` |
| [Source ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.2/mik1e80-moonharness-0.1.2.zip) | `4583e94af049950164019bf0c2d32366ea8c43ef1197192d9c9783879664029e` |
| [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.2/SHA256SUMS) | `57f226bb8496f9bb82f24a16b882b2221c520d46dd0d80df916fcdf70f30439e` |

An independent MoonBit project imported the unpacked source via a local workspace and verified configuration parsing and dependency layers. The separately verified Mooncakes release is 0.1.1.

## v0.1.1 published

This patch updates the redistribution materials and release workflow on the v0.1 line. The release workflow uses the pinned MoonBit and Async snapshots, checks the license inventory, builds and smoke-tests the optimized Linux executable, and verifies the contents of both archives after extraction.

The [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.1) contains the audited Linux tarball, source ZIP and SHA256SUMS. All three public assets were downloaded again and matched the [tag CI](https://github.com/mik1e80/moonharness/actions/runs/47735517768) outputs. Run `sha256sum -c SHA256SUMS` after downloading the assets. The tarball includes BUILD_INFO.json and SBOM.spdx.json alongside all license texts.

The [Mooncakes v0.1.1 source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) was installed by exact version and imported successfully in a separate MoonBit project. See the [audit record](COMPLIANCE_AUDIT.md) for post-publication evidence.

## v0.1.0 historical publication

The historical [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) still provides the source archive and the historical checksum file. The Linux tarball was withdrawn on 2026-12-06 after its missing third-party notices were verified. The [Mooncakes source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0) is still available.

See the [audit record](COMPLIANCE_AUDIT.md) for the withdrawn digest and source inspection.
