# Release history and verification

## v0.1.7 on Mooncakes

2026-12-31 14:01:40 UTC 发布的 [Mooncakes 0.1.7](https://mooncakes.io/docs/mik1e80/moonharness%400.1.7) 对应 [源码 4333c8f](https://github.com/mik1e80/moonharness/commit/4333c8f0b4738e226200c4c3e3c9d478c1306e1c)。[三平台功能 CI](https://github.com/mik1e80/moonharness/actions/runs/52976549878) 与 [Linux 许可及双构建](https://github.com/mik1e80/moonharness/actions/runs/52976549888) 通过。未登录的 Linux RC3 独立项目从注册中心安装精确版本、严格检查及运行公开 API 示例成功；96/96 文件与发布源码逐字节一致，PDF Noto CJK 与 OFL 材料均保留。注册表 SHA-256 `b7ebc8e1280485d3ac5bf02a2884d3a0579c94421f5af2fee8ba5648c38cf843` 与上传 ZIP 一致。此处为发布后文档记录，不代表更新 GitHub CLI 二进制或既有 0.1.6 包。

## Verification procedure (retained)

Before subsequent publication, verify the exact candidate
commit on Linux, Windows and macOS using the functional workflow; verify the
Linux audited double-build workflow, package checksums and an independent
consumer of the candidate source archive. All CI jobs require the independently audited RC3 SDK and Core archive
SHA-256 pins in .github/actions/moonbit/action.yml. If either digest differs,
the job must halt before unpacking; review provenance before updating a pin.
This is an infrastructure halt, not proof of a code regression. Publish an
immutable tag and artifacts only after these checks pass; verify registry
installation by exact version and update public version links after publication.
Local test evidence cannot substitute for remote CI.

## v0.1.6 on Mooncakes

[Mooncakes 0.1.6](https://mooncakes.io/docs/mik1e80/moonharness%400.1.6) · [source dd92f5b1](https://github.com/mik1e80/moonharness/commit/dd92f5b1f81ead2ecd492a95289d8baf015462c0) · [functional checks](https://github.com/mik1e80/moonharness/actions/runs/52716579060) · [audited build](https://github.com/mik1e80/moonharness/actions/runs/52716579052). Registry SHA-256: `359ea77ab268b64e7e4ef9544d027393ec9652c55f805be4377d7455072da7a5`. Published 2026-12-31; an independent Linux RC3 installation passed strict checking and public API tests; 91 installed files matched the source. The proposal PDF in 0.1.6 had unresolved font provenance. The 0.1.7 release replaces it with OFL Noto CJK and records the source license; this does not modify the already-published 0.1.6 package.

## v0.1.5 on GitHub

[GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.5) · [commit 1c5e3b8](https://github.com/mik1e80/moonharness/commit/1c5e3b8e0215d54bcaf1ebc023eea0e8346d071a) · [platform checks](https://github.com/mik1e80/moonharness/actions/runs/50467946968) · [audited build](https://github.com/mik1e80/moonharness/actions/runs/50467946995)

Download all three assets and run `sha256sum -c SHA256SUMS` to check both archives. The Linux executable requires util-linux `setsid`. Use the [local workspace instructions](../README.md) for the v0.1.5 module ZIP. At the time, the verified Mooncakes installation was v0.1.4; 0.1.6 is recorded separately above.

| File | Published SHA-256 |
| --- | --- |
| [Linux x86-64](https://github.com/mik1e80/moonharness/releases/download/v0.1.5/moonharness-v0.1.5-linux-x86_64.tar.gz) | `0bf7a1fdcc25e8d0140a379b4b640512714021d8e3340f0e4270bce68a7f6537` |
| [Module ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.5/mik1e80-moonharness-0.1.5.zip) | `93a5434416a1ab673aab2cdee1056aec8184e8f9614296becd89e018635fdfdd` |
| [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.5/SHA256SUMS) | `078ed8841873d909d3d0489873845f3f9861eadbaa6dcfb1959d2f38ffa0c4ec` |

## v0.1.4 on GitHub and Mooncakes

[GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.4) · [Mooncakes 0.1.4](https://mooncakes.io/docs/mik1e80/moonharness@0.1.4) · [commit 4098723](https://github.com/mik1e80/moonharness/commit/40987230429cd19ccd7eb30131fade401e42777c) · [functional checks](https://github.com/mik1e80/moonharness/actions/runs/49764776132) · [release build](https://github.com/mik1e80/moonharness/actions/runs/49764776198)

Download all three files to one directory and run `sha256sum -c SHA256SUMS` to verify both archives.

| File | Published SHA-256 |
| --- | --- |
| [Linux x86-64](https://github.com/mik1e80/moonharness/releases/download/v0.1.4/moonharness-v0.1.4-linux-x86_64.tar.gz) | `e6bfd96ed1d333b700d78fe55fad045208b02b5ffa4bbfdec7c7db16a469cb4f` |
| [Module ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.4/mik1e80-moonharness-0.1.4.zip) | `8ff2f65e4d0c1593e123104409c5b63cef1acd4fb93c0ecc2a6972949a098be1` |
| [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.4/SHA256SUMS) | `e5b4bc49b0f13c3062b306bacdb27fec3c1033669da487ed8b6ef3f6c937fe14` |

Mooncakes accepted the publication under `mik1e80` (HTTP 200). A new project installed `mik1e80/moonharness@0.1.4` with `moon add` and passed the [Native import and dependency planning checks](ACCEPTANCE.md). All 76 files from the module ZIP matched their installed counterparts by SHA-256.

The 0.1.4 workflow uses the commit timestamp for SPDX and archive entries, normalizes file permissions and ordering and compares the archives from two clean clones built at the same absolute path on one runner. The absolute build path is an input. Moving the checkout changed the Native executable in the initial comparison. This check covers the pinned toolchain and fixed build environment only.

## v0.1.3 on GitHub

[Published release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.3) · [commit edd5167](https://github.com/mik1e80/moonharness/commit/edd51677859982b739a5c2c80fd1887afbb869ff) · [original build](https://github.com/mik1e80/moonharness/actions/runs/49118757363) · [checksums](https://github.com/mik1e80/moonharness/releases/download/v0.1.3/SHA256SUMS)

| File | Published SHA-256 |
| --- | --- |
| Linux tar.gz | `5ab88387e80a0cde4f54aaec3eae7d66ca24685962ef542598f302ea9d6698b4` |
| Module ZIP | `fe894a13cc706f29b907161855605578eb32f7e2b50b186556d53ce3eaf70127` |
| Linux executable | `3245b53c92348bb46b76633bc5eb9da11968632026f6559a91acad28bf621263` |

The [local workspace instructions](../README.md) use the published module ZIP. The Mooncakes install verified at that time targeted 0.1.1 (fdb13e7). Use the checksums above for the original assets. Repackaging v0.1.3 at a later time can change archive hashes.

## v0.1.2 on GitHub

The [release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.2) uses commit [`5c76984`](https://github.com/mik1e80/moonharness/commit/5c7698475be011141404f1092ebaa75b1ece42ac). Both the [functional checks](https://github.com/mik1e80/moonharness/actions/runs/49003605206) and [packaging checks](https://github.com/mik1e80/moonharness/actions/runs/49003605150) passed. Each public download matched its tag build. The extracted Linux and source archives each passed all ten license file checks. The Linux BUILD_INFO.json matched the tag commit and executable digest.

| File | SHA-256 |
| --- | --- |
| [Linux x86-64](https://github.com/mik1e80/moonharness/releases/download/v0.1.2/moonharness-v0.1.2-linux-x86_64.tar.gz) | `8aeae7cc90cb979ea30fda0bd2c9619411777d5401c897a3e2be0f326d0de6a9` |
| [Source ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.2/mik1e80-moonharness-0.1.2.zip) | `4583e94af049950164019bf0c2d32366ea8c43ef1197192d9c9783879664029e` |
| [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.2/SHA256SUMS) | `57f226bb8496f9bb82f24a16b882b2221c520d46dd0d80df916fcdf70f30439e` |

An independent MoonBit project imported the unpacked source via a local workspace and verified configuration parsing and dependency layers. The Mooncakes release verified at that time was 0.1.1.

## v0.1.1 published

This patch updates the redistribution materials and release workflow on the v0.1 line. The release workflow uses the pinned MoonBit and Async snapshots, checks the license inventory, builds and smoke-tests the optimized Linux executable, and verifies the contents of both archives after extraction.

The [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.1) contains the audited Linux tarball, source ZIP and SHA256SUMS. All three public assets were downloaded again and matched the [tag CI](https://github.com/mik1e80/moonharness/actions/runs/47735517768) outputs. Run `sha256sum -c SHA256SUMS` after downloading the assets. The tarball includes BUILD_INFO.json and SBOM.spdx.json alongside all license texts.

The [Mooncakes v0.1.1 source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) was installed by exact version and imported successfully in a separate MoonBit project. See the [audit record](COMPLIANCE_AUDIT.md) for post-publication evidence.

## v0.1.0 historical publication

The historical [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) still provides the source archive and the historical checksum file. The Linux tarball was withdrawn on 2026-12-06 after its missing third-party notices were verified. The [Mooncakes source module](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0) is still available.

See the [audit record](COMPLIANCE_AUDIT.md) for the withdrawn digest and source inspection.
