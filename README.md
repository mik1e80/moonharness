# MoonHarness

MoonHarness 是用 MoonBit 编写的多进程集成测试编排引擎。配置先构建服务依赖图，再按就绪状态启动下游。运行结束时按逆拓扑顺序回收已启动的进程，并输出可定位到根因服务的 JSON 报告。

GitHub CLI/源码附件最新为 **v0.1.5**；[Mooncakes 0.1.6](https://mooncakes.io/docs/mik1e80/moonharness%400.1.6) 已正式公开（独立安装测试通过）。以下安装入口区分发布渠道，避免将历史 CLI 附件与最新库源码等同。

本源码版本 **v0.1.7** 是待审查的候选版，尚未发布到 Mooncakes。保留 v0.1.6 的[动态端口示例](examples/auto.json)、[探针与场景诊断](docs/API.md)和 macOS 进程组回收，并补强配置与报告读取边界、申报 PDF 开源字体来源。`report` 会检查报告的已知字段类型，仅接受不超过 16 MiB 的普通本地文件（拒绝末级符号链接），最新文件损坏时退出码为 2。运行动态端口示例请参阅[配置说明](docs/CONFIG.md)。

## 获取正式版

| 用途 | 版本和入口 |
| --- | --- |
| Linux x86-64 命令行 | [GitHub Release v0.1.5](https://github.com/mik1e80/moonharness/releases/tag/v0.1.5) · [Linux 压缩包](https://github.com/mik1e80/moonharness/releases/download/v0.1.5/moonharness-v0.1.5-linux-x86_64.tar.gz) · [SHA256SUMS](https://github.com/mik1e80/moonharness/releases/download/v0.1.5/SHA256SUMS) |
| MoonBit 库 | [Mooncakes 0.1.6](https://mooncakes.io/docs/mik1e80/moonharness%400.1.6) · `moon add mik1e80/moonharness@0.1.6` |
| 本地导入 v0.1.5 | [模块源码 ZIP](https://github.com/mik1e80/moonharness/releases/download/v0.1.5/mik1e80-moonharness-0.1.5.zip) · [发布提交 1c5e3b8](https://github.com/mik1e80/moonharness/commit/1c5e3b8e0215d54bcaf1ebc023eea0e8346d071a) |

使用 Mooncakes 时，在项目根目录执行表中的安装命令，在使用该库的 `moon.pkg` 的 `import` 块中加入 `"mik1e80/moonharness" @harness,`，然后运行 `moon check --target native`。[独立项目验证](docs/ACCEPTANCE.md) · [API 示例](docs/API.md)

使用源码 ZIP 时，解压到 `source/`，使 `source/moon.mod` 与 `consumer/moon.mod` 分别存在。在两者的父目录写入 `moon.work`，内容为 `members = ["source", "consumer"]`。在消费者的 `moon.mod` 中声明依赖 `mik1e80/moonharness@0.1.5`，按上面的方法导入和检查。

Linux CLI 需要 util-linux 提供的 `setsid`。按[发布记录](docs/RELEASE.md)核验下载文件后，解压并运行 `./moonharness --version`。v0.1.5 支持 HTTP 慢响应、挂起重试和 IPv6 环回探测，详见[配置说明](docs/CONFIG.md)。

`report --latest` 按 report.json 修改时间选择。时间相同时，自 0.1.4 起按路径字符字典序取最大项，0.1.2 和 0.1.3 先比较路径长度。准确追踪并发会话请使用 `moonharness report <run 打印的报告路径>`。

### 历史版本

- [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.1) 提供已核对的 Linux x86-64 压缩包、源码 ZIP 和 SHA256SUMS。
- [Mooncakes](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) 可用 `moon add mik1e80/moonharness@0.1.1` 安装，已在独立项目中验证。

原 v0.1.0 Linux 二进制因许可声明遗漏已撤下。[历史 Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) 保留源码 ZIP 和历史校验文件。

v0.1.1 整改版补齐再分发所需的第三方材料。自有源码采用 [Apache-2.0](LICENSE)。发布包的第三方许可见 [NOTICE](NOTICE)、[第三方索引](THIRD_PARTY_NOTICES.md)及[发布记录](docs/RELEASE.md)。

## 快速体验

主分支要求 `moonc` 1.0.0-rc3 或更高版本。安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和平台 C 编译环境，用 `moon version --all` 核对 **moonc** 一行。CI 固定使用 `v1.0.0-rc3+59b6157b9`，各平台 SDK 与 Core 的 SHA-256 见[安装步骤](.github/actions/moonbit/action.yml)。

Linux 需要 util-linux 的 `setsid`，macOS 需要 `/usr/bin/perl` 和 POSIX::setsid，Windows 需要支持嵌套 Job Object。以下命令在仓库根目录运行，示例由操作系统动态分配回环端口。

```sh
moon update
moon build --target native cmd/moonharness examples/fixture
moon run --target native cmd/moonharness -- validate --config examples/auto.json
moon run --target native cmd/moonharness -- plan --config examples/auto.json
moon run --target native cmd/moonharness -- run --config examples/auto.json -- _build/native/debug/build/examples/fixture/fixture.exe smoke auto
moon run --target native cmd/moonharness -- report --latest
```

MoonBit Native 构建产物使用 `.exe` 后缀，包括 Linux。示例启动 Auth、Storage 和 API 三个进程。Auth 和 Storage 可同时启动，API 等待两者就绪。Smoke 进程请求 API 的 `/summary` 并验证它确实组合了两个上游响应。启动计划是 `[["auth","storage"],["api"]]`，服务回收顺序是 API、Storage、Auth。

成功时报告包含 `"success":true` 和 `"scenario_exit_code":0`。运行后，CLI 打印报告路径。`.moonharness/<run-id>/` 包含 report.json、events.jsonl、services.json 和每个进程的两路日志。服务和场景可以通过 MOONHARNESS_FIXTURE_DIR 共享临时数据，回收后目录自动移除。退出状态为 0 表示成功，1 表示会话失败，2 表示调用、输入或报告写入错误。省略外部命令会在服务全部就绪之后立即结束会话。

[更多可运行示例](examples/README.md) 包含单服务启动和依赖故障回滚。

## 配置与实现

- [配置字段、默认值和路径规则](docs/CONFIG.md)
- [调度、故障传播与报告](docs/ARCHITECTURE.md)
- [范围与已知边界](docs/SCOPE.md)
- [生态对比](docs/ECOSYSTEM_GAP.md)
- [关键测试与平台验证](docs/TEST_PLAN.md)
- [项目申报说明](docs/PROPOSAL.md)
- [MoonBit API](docs/API.md) · [路线图](docs/ROADMAP.md) · [发布记录](docs/RELEASE.md)

Linux 需要 PATH 中的 util-linux setsid。超时、服务崩溃或收到中断时，运行器回收服务和场景进程组内的后代。仅运行受信任的本地配置和程序。参见 [安全说明](SECURITY.md)。
