# MoonHarness 交付与验收

## 交付清单

| 交付物 | 内容与链接 |
| --- | --- |
| 源码和使用说明 | [公开 GitHub 仓库](https://github.com/mik1e80/moonharness) · [README](../README.md) · [配置说明](CONFIG.md) · [MoonBit API](API.md) |
| Linux x86-64 CLI | [GitHub Release v0.1.2](https://github.com/mik1e80/moonharness/releases/tag/v0.1.2) 提供 Linux 压缩包、源码 ZIP 和 SHA256SUMS。解压后运行 `./moonharness --help`，系统需提供 util-linux 的 `setsid`。 |
| MoonBit 模块 | [Mooncakes 0.1.1](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) · [已核验的版本与安装记录](RELEASE.md) |
| 可运行示例 | [示例说明](../examples/README.md) · [单服务](../examples/basic/config.json) · [三服务](../examples/multi-service/config.json) · [故障回滚](../examples/failure-recovery/config.json) |
| 申报材料 | [一页 Markdown](PROPOSAL.md) · [一页 PDF](../output/pdf/moonharness-proposal.pdf) |
| 技术与开源说明 | [架构](ARCHITECTURE.md) · [范围](SCOPE.md) · [生态对比](ECOSYSTEM_GAP.md) · [Apache-2.0 许可证](../LICENSE) · [第三方来源](../THIRD_PARTY_NOTICES.md) |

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
