# Release history and verification

## v0.1.3 on GitHub

[Published release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.3) · [commit edd5167](https://github.com/mik1e80/moonharness/commit/edd51677859982b739a5c2c80fd1887afbb869ff) · [original build](https://github.com/mik1e80/moonharness/actions/runs/49118757363) · [checksums](https://github.com/mik1e80/moonharness/releases/download/v0.1.3/SHA256SUMS)

| File | Published SHA-256 |
| --- | --- |
| Linux tar.gz | `5ab88387e80a0cde4f54aaec3eae7d66ca24685962ef542598f302ea9d6698b4` |
| Module ZIP | `fe894a13cc706f29b907161855605578eb32f7e2b50b186556d53ce3eaf70127` |
| Linux executable | `3245b53c92348bb46b76633bc5eb9da11968632026f6559a91acad28bf621263` |

The [local workspace instructions](../README.md) use the published module ZIP. The verified Mooncakes install targets 0.1.1 (fdb13e7). Use the checksums above for the original assets. Repackaging v0.1.3 at a later time can change archive hashes.

The 0.1.4 workflow uses the commit timestamp for SPDX and archive entries, normalizes file permissions and ordering and compares the archives from two clean clones built at the same absolute path on one runner. The absolute build path is an input. Moving the checkout changed the Native executable in the initial comparison. This check covers the pinned toolchain and fixed build environment only.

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
