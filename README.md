# MoonHarness

MoonHarness 是用 MoonBit 编写的多进程集成测试编排引擎。配置先构建服务依赖图，再按就绪状态启动下游。运行结束时按逆拓扑顺序回收已启动的进程，并输出可定位到根因服务的 JSON 报告。

## 发布状态

`0.2.0` 是当前候选版本，包含动态端口、运行身份校验、分层并行回收、会话资源预算和诊断报告。发布步骤见 [发布记录](docs/RELEASE.md)。

`0.1.0` 已发布。

- [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) 保留模块源码与历史校验文件。原 Linux x86-64 二进制因缺少适用的第三方声明已撤下。
- [Mooncakes](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0) 提供 MoonBit 模块，可用 `moon add mik1e80/moonharness@0.1.0` 安装。

v0.1.1 整改版补齐再分发所需的第三方材料。自有源码采用 [Apache-2.0](LICENSE)。发布包的第三方许可见 [NOTICE](NOTICE)、[第三方索引](THIRD_PARTY_NOTICES.md)及[发布记录](docs/RELEASE.md)。

## 快速体验

安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和 Native C 编译环境后，在仓库根目录执行。三服务示例使用系统分配的环回端口，可同时启动多个会话。

```sh
moon update
moon build --target native cmd/moonharness examples/fixture
moon run --target native cmd/moonharness -- validate --config examples/multi-service/config.json
moon run --target native cmd/moonharness -- plan --config examples/multi-service/config.json
moon run --target native cmd/moonharness -- run --config examples/multi-service/config.json -- _build/native/debug/build/examples/fixture/fixture.exe smoke
moon run --target native cmd/moonharness -- report --latest
```

MoonBit Native 构建产物使用 `.exe` 后缀，包括 Linux。示例启动 Auth、Storage 和 API 三个进程。Auth 和 Storage 可同时启动，API 等待两者就绪。Smoke 进程请求 API 的 `/summary` 并验证它确实组合了两个上游响应。启动计划是 `[["auth","storage"],["api"]]`，API 先回收，Storage 和 Auth 在下一层并行回收。

运行后，CLI 打印报告路径。`.moonharness/<run-id>/` 包含 report.json、events.jsonl、services.json 和每个进程的两路日志。服务和场景可以通过 MOONHARNESS_FIXTURE_DIR 共享临时数据，回收后目录自动移除。退出状态为 0 表示成功，1 表示会话失败，2 表示调用、输入或报告写入错误。省略外部命令会在服务全部就绪之后立即结束会话。

`report --junit --latest` 输出可供 CI 收集的 JUnit XML。`report --compare BEFORE AFTER` 输出两次运行的主要结果差异。`prune --keep 10` 预览超出保留数量的已完成报告，追加 `--apply` 才执行清理。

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
