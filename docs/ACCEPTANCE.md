# MoonHarness 交付与验收

## 交付清单

| 交付物 | 内容与链接 |
| --- | --- |
| 源码和使用说明 | [公开 GitHub 仓库](https://github.com/mik1e80/moonharness) · [README](../README.md) · [配置说明](CONFIG.md) · [MoonBit API](API.md) |
| Linux x86-64 CLI | [GitHub Release v0.1.5](https://github.com/mik1e80/moonharness/releases/tag/v0.1.5) 提供 Linux 压缩包、源码 ZIP 和 SHA256SUMS。解压后运行 `./moonharness --help`，系统需提供 util-linux 的 `setsid`。 |
| MoonBit 模块 | [Mooncakes 0.1.7](https://mooncakes.io/docs/mik1e80/moonharness%400.1.7) · [已核验的版本与安装记录](RELEASE.md) |
| 可运行示例 | [示例说明](../examples/README.md) · [单服务](../examples/basic/config.json) · [三服务](../examples/multi-service/config.json) · [故障回滚](../examples/failure-recovery/config.json) |
| 申报材料 | [一页 Markdown](PROPOSAL.md) · [一页 PDF](../output/pdf/moonharness-proposal.pdf) |
| 技术与开源说明 | [架构](ARCHITECTURE.md) · [范围](SCOPE.md) · [生态对比](ECOSYSTEM_GAP.md) · [Apache-2.0 许可证](../LICENSE) · [第三方来源](../THIRD_PARTY_NOTICES.md) |

## v0.1.7 Mooncakes 交付证据

2026-12-31 14:01:40 UTC 发布的 [Mooncakes 0.1.7](https://mooncakes.io/docs/mik1e80/moonharness%400.1.7) 对应 [源码 4333c8f](https://github.com/mik1e80/moonharness/commit/4333c8f0b4738e226200c4c3e3c9d478c1306e1c)。[三平台功能 CI](https://github.com/mik1e80/moonharness/actions/runs/52976549878) 与 [Linux 许可及双构建](https://github.com/mik1e80/moonharness/actions/runs/52976549888) 通过。未登录的 Linux RC3 独立项目从注册中心安装精确版本、严格检查及运行公开 API 示例成功；96/96 文件与发布源码逐字节一致，PDF Noto CJK 与 OFL 材料均保留。注册表 SHA-256 `b7ebc8e1280485d3ac5bf02a2884d3a0579c94421f5af2fee8ba5648c38cf843` 与上传 ZIP 一致。此处为发布后文档记录，不代表更新 GitHub CLI 二进制或既有 0.1.6 包。

## v0.1.6 Mooncakes 交付证据

2026-12-31 已从 [dd92f5b1](https://github.com/mik1e80/moonharness/commit/dd92f5b1f81ead2ecd492a95289d8baf015462c0) 发布公开库；[三平台 CI](https://github.com/mik1e80/moonharness/actions/runs/52716579060) 与 [Linux 双构建](https://github.com/mik1e80/moonharness/actions/runs/52716579052) 均通过。独立 Linux RC3 项目从注册中心安装该精确版本，严格检查、依赖分层、逆序回收、传递影响与动态端口解析示例通过；实际安装的 91 个文件与发布源码逐字节一致。v0.1.7 候选修复不在此前发布包中，不能将这些结果视作 v0.1.7 完成验收。

## v0.1.5 GitHub 交付证据

[发布提交 1c5e3b8](https://github.com/mik1e80/moonharness/commit/1c5e3b8e0215d54bcaf1ebc023eea0e8346d071a) 通过了 [Windows、Linux、macOS 检查](https://github.com/mik1e80/moonharness/actions/runs/50467946968)和 [Linux 双构建与许可核查](https://github.com/mik1e80/moonharness/actions/runs/50467946995)。三个公开附件的 SHA-256 均与 CI 候选包一致。Linux 包和源码 ZIP 各有 10 份许可文件通过校验。[下载与摘要](RELEASE.md)

v0.1.5 的模块通过 GitHub ZIP 分发。当时 Mooncakes 独立安装验证对应下方的 v0.1.4。

## v0.1.4 交付证据

[发布提交 4098723](https://github.com/mik1e80/moonharness/commit/40987230429cd19ccd7eb30131fade401e42777c) 的[功能检查](https://github.com/mik1e80/moonharness/actions/runs/49764776132)和[双构建与许可核查](https://github.com/mik1e80/moonharness/actions/runs/49764776198)均通过。标签上的[功能检查](https://github.com/mik1e80/moonharness/actions/runs/49796731126)和[打包检查](https://github.com/mik1e80/moonharness/actions/runs/49796731085)也已通过。[附件与 SHA-256](RELEASE.md) · [平台范围](COMPATIBILITY.md)

在 Windows 上新建独立 MoonBit 项目，未使用本地工作区覆盖依赖。执行 `moon add mik1e80/moonharness@0.1.4` 后，项目依赖和实际安装的模块均为 0.1.4。安装目录中与 GitHub 模块 ZIP 对应的 76 个文件逐一通过 SHA-256 比对。

在 `cmd/smoke` 中以 `@harness` 导入 `mik1e80/moonharness`。`moon check --target native --deny-warn` 和 `moon run --target native cmd/smoke` 均通过。示例用 `parse_config(...).validate()` 解析 api 依赖 db 的配置，断言 `layers()` 返回 `[["db"], ["api"]]`，`shutdown_order()` 返回 `["api", "db"]`。

## v0.1.3 交付证据

| 用途 | 版本和入口 |
| --- | --- |
| Linux x86-64 命令行 | [GitHub Release v0.1.3](https://github.com/mik1e80/moonharness/releases/tag/v0.1.3) · [压缩包](https://github.com/mik1e80/moonharness/releases/download/v0.1.3/moonharness-v0.1.3-linux-x86_64.tar.gz) · [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.3/SHA256SUMS) |
| 本地导入 v0.1.3 | [模块源码 ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.3/mik1e80-moonharness-0.1.3.zip) · [发布提交 edd5167](https://github.com/mik1e80/moonharness/commit/edd51677859982b739a5c2c80fd1887afbb869ff) |
| Mooncakes 注册表 | [0.1.1](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) · [对应提交 fdb13e7](https://github.com/mik1e80/moonharness/commit/fdb13e706a0027d83ae753a0db37ade2173beff7) · `moon add mik1e80/moonharness@0.1.1` |

[功能检查](https://github.com/mik1e80/moonharness/actions/runs/49118757324) 与[实际发布包构建](https://github.com/mik1e80/moonharness/actions/runs/49118757363) 对应同一提交。独立项目通过 moon.work 导入模块 ZIP，验证了配置解析、依赖分层和逆序关闭计划。当时验证的注册表版本为 0.1.1。[平台范围](COMPATIBILITY.md) · [完整性核验](RELEASE.md)

## v0.1.2 验证证据

提交 [`5c76984`](https://github.com/mik1e80/moonharness/commit/5c7698475be011141404f1092ebaa75b1ece42ac) 对应 Linux CLI 和 GitHub 源码 ZIP。[Linux 功能验证](https://github.com/mik1e80/moonharness/actions/runs/49003605206)通过了最新报告选择、三服务集成、Linux 进程组回收、I/O 故障以及 100 轮连续启动和回收。[发布包核查](https://github.com/mik1e80/moonharness/actions/runs/49003605150)通过了工具链、许可、二进制和源码归档检查。

三个公开附件的 SHA-256 均与标签构建一致。独立 MoonBit 项目通过本地工作区导入了该版源码 ZIP，完成配置解析和依赖分层验证。[分发校验记录](RELEASE.md)

## 报告读取验收

在同一工作目录依次运行[单服务、三服务、故障回滚](../examples/README.md)。退出码应为 0、0、1。保存第三次运行打印的报告路径，比较 `moonharness report --latest` 和 `moonharness report <路径>` 的 `run_id`。两者应一致，且 `success` 为 false，`failure.service` 为 auth。对应的 services.json 中，api 为 blocked，worker 为 stopped。

2026 年 12 月 13 日在 Windows Native 上复核了上述流程。修复后两种读取方式返回同一次失败会话。v0.1.0 和 v0.1.1 用户可按路径读取，避免选中旧报告。

## 历史验证证据

- [v0.1.1 功能检查](https://github.com/mik1e80/moonharness/actions/runs/47735517810) 通过三服务集成、进程组回收、日志与报告写入故障以及 100 轮启动和回收。[复现命令](TEST_PLAN.md)
- [v0.1.1 分发核查](COMPLIANCE_AUDIT.md) 记录了发布文件、许可材料和独立项目安装验证。
- [v0.1.0 的 Linux CI](https://github.com/mik1e80/moonharness/actions/runs/46644603790) 保留首版功能记录。该版二进制因缺少第三方许可声明已撤下，[历史发布页](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) 仅保留源码和历史校验文件。
