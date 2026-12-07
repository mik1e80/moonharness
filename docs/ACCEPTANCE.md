# MoonHarness v0.1.0 最终验收

验收日期为 2026 年 12 月 2 日。对照原计划检查了 v0.1.0 的核心功能、可运行示例、验证证据、发布和申报材料。除由参赛者处理的报名表外，未发现其他阻塞工程交付的缺项。官方验收结果由主办方决定。

GitHub Release 和 Mooncakes 使用发布提交 [`fd48a3b`](https://github.com/mik1e80/moonharness/commit/fd48a3bb27bd13bccbea945c2fbaf2f4d50c15a8)。验收时补齐的单服务与故障回滚示例在主分支提交 [`b502f9a`](https://github.com/mik1e80/moonharness/commit/b502f9aed3f877f4637d336a8849f72cc34af401)，属于发布后的示例与文档补充。

## 交付清单

| 交付物 | 内容与链接 |
| --- | --- |
| 源码和使用说明 | [公开 GitHub 仓库](https://github.com/mik1e80/moonharness) · [README](../README.md) · [配置说明](CONFIG.md) · [MoonBit API](API.md) |
| Linux x86-64 CLI | [GitHub Release v0.1.0](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) · [二进制压缩包](https://github.com/mik1e80/moonharness/releases/download/v0.1.0/moonharness-v0.1.0-linux-x86_64.tar.gz) · [源码 ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.0/mik1e80-moonharness-0.1.0.zip) · [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.0/SHA256SUMS) |
| MoonBit 模块 | [Mooncakes v0.1.0](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0)，可用 `moon add mik1e80/moonharness@0.1.0` 安装。 |
| 可运行示例 | [示例说明](../examples/README.md) · [单服务](../examples/basic/config.json) · [三服务](../examples/multi-service/config.json) · [故障回滚](../examples/failure-recovery/config.json) |
| 申报材料 | [一页 Markdown](PROPOSAL.md) · [一页 PDF](../output/pdf/moonharness-proposal.pdf) |
| 技术与开源说明 | [架构](ARCHITECTURE.md) · [范围](SCOPE.md) · [生态对比](ECOSYSTEM_GAP.md) · [Apache-2.0 许可证](../LICENSE) · [第三方来源](../THIRD_PARTY_NOTICES.md) |

## 验证证据

| 验证项 | 已确认结果 |
| --- | --- |
| 发布提交 CI | [Linux CI](https://github.com/mik1e80/moonharness/actions/runs/46644603790) 通过静态检查、构建、图与配置用例、三服务集成和发布打包。 |
| 异常与回收 | 同一 CI 覆盖 Linux 进程组在就绪超时、场景超时、组长崩溃、SIGINT 和 SIGTERM 后的回收，以及日志截断、I/O 故障和 100 轮连续启动与回收。[归档运行报告](https://github.com/mik1e80/moonharness/actions/runs/46644603790/artifacts/15487116472) · [复现命令](TEST_PLAN.md) |
| 新增示例 | Windows Native 上单服务示例退出状态为 0，worker 已停止。故障示例退出状态为 1，报告识别 auth 为根因，api 被阻止启动，worker 已回收。 |
| Mooncakes 可用性 | 公开版本页返回 HTTP 200。独立项目从注册表下载 0.1.0 后成功导入模块，解析配置并验证依赖分层。 |
| 发布文件完整性 | GitHub Release 的二进制包、源码 ZIP 和校验文件上传后已核对 SHA-256。[发布记录](RELEASE.md) |

验收时仅运行了定向静态检查、原生构建及两个新增示例。本文汇总已有证据。核心 MoonBit 实现约 1,302 行，不含测试、示例、空行和注释，低于活动的参考规模。活动说明将代码量列为参考指标。[活动说明](https://bxup9uklfcb.feishu.cn/wiki/KNrVwEVFziPHiGkQtwhc6w3gndd)

## v0.1.0 分发核查更正

原验收覆盖功能、开源许可证和发布链接，遗漏了对下载包内嵌第三方代码许可的检查。旧 Linux 二进制以及核实存在相同遗漏的 CI 候选包已撤下。功能验收记录保留，分发整改证据见 [COMPLIANCE_AUDIT.md](COMPLIANCE_AUDIT.md)。
