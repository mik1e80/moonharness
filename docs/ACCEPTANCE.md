# MoonHarness 交付与验收

## 交付清单

| 交付物 | 内容与链接 |
| --- | --- |
| 源码和使用说明 | [公开 GitHub 仓库](https://github.com/mik1e80/moonharness) · [README](../README.md) · [配置说明](CONFIG.md) · [MoonBit API](API.md) |
| Linux x86-64 CLI | [GitHub 最新正式版](https://github.com/mik1e80/moonharness/releases/latest) 提供 Linux 压缩包、源码 ZIP 和 SHA256SUMS。解压后运行 `./moonharness --help`，系统需提供 util-linux 的 `setsid`。 |
| MoonBit 模块 | [Mooncakes](https://mooncakes.io/docs/mik1e80/moonharness) · [已核验的版本与安装记录](RELEASE.md) |
| 可运行示例 | [示例说明](../examples/README.md) · [单服务](../examples/basic/config.json) · [三服务](../examples/multi-service/config.json) · [故障回滚](../examples/failure-recovery/config.json) |
| 申报材料 | [一页 Markdown](PROPOSAL.md) · [一页 PDF](../output/pdf/moonharness-proposal.pdf) |
| 技术与开源说明 | [架构](ARCHITECTURE.md) · [范围](SCOPE.md) · [生态对比](ECOSYSTEM_GAP.md) · [Apache-2.0 许可证](../LICENSE) · [第三方来源](../THIRD_PARTY_NOTICES.md) |

## 报告读取验收

在同一工作目录依次运行[单服务、三服务、故障回滚](../examples/README.md)。退出码应为 0、0、1。保存第三次运行打印的报告路径，比较 `moonharness report --latest` 和 `moonharness report <路径>` 的 `run_id`。两者应一致，且 `success` 为 false，`failure.service` 为 auth。对应的 services.json 中，api 为 blocked，worker 为 stopped。

2026 年 12 月 13 日在 Windows Native 上复核了上述流程。修复后两种读取方式返回同一次失败会话。v0.1.0 和 v0.1.1 用户可按路径读取，避免选中旧报告。

## 历史验证证据

- [v0.1.1 功能检查](https://github.com/mik1e80/moonharness/actions/runs/47735517810) 通过三服务集成、进程组回收、日志与报告写入故障以及 100 轮启动和回收。[复现命令](TEST_PLAN.md)
- [v0.1.1 分发核查](COMPLIANCE_AUDIT.md) 记录了发布文件、许可材料和独立项目安装验证。
- [v0.1.0 的 Linux CI](https://github.com/mik1e80/moonharness/actions/runs/46644603790) 保留首版功能记录。该版二进制因缺少第三方许可声明已撤下，[历史发布页](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) 仅保留源码和历史校验文件。
