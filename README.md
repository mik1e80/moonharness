# MoonHarness

MoonHarness 是用 MoonBit 编写的多进程集成测试编排引擎。配置先构建服务依赖图，再按就绪状态启动下游。运行结束时按逆拓扑顺序回收已启动的进程，并输出可定位到根因服务的 JSON 报告。

## 获取正式版

[GitHub Release v0.1.2](https://github.com/mik1e80/moonharness/releases/tag/v0.1.2)（Linux CLI 和源码） · [Mooncakes 0.1.1](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1)（库） · [交付与验证证据](docs/ACCEPTANCE.md)

从 v0.1.2 起，`report --latest` 按已完成的 report.json 文件修改时间选择报告，时间相同时按路径降序选择。要复查指定会话，可运行 `moonharness report <报告路径>`。v0.1.0 和 v0.1.1 可能返回旧报告，建议直接使用 `run` 打印的路径。

### 历史版本

- [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.1) 提供已核对的 Linux x86-64 压缩包、源码 ZIP 和 SHA256SUMS。
- [Mooncakes](https://mooncakes.io/docs/mik1e80/moonharness%400.1.1) 可用 `moon add mik1e80/moonharness@0.1.1` 安装，已在独立项目中验证。

原 v0.1.0 Linux 二进制因许可声明遗漏已撤下。[历史 Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) 保留源码 ZIP 和历史校验文件。

v0.1.1 整改版补齐再分发所需的第三方材料。自有源码采用 [Apache-2.0](LICENSE)。发布包的第三方许可见 [NOTICE](NOTICE)、[第三方索引](THIRD_PARTY_NOTICES.md)及[发布记录](docs/RELEASE.md)。

## 快速体验

安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和 Native C 编译环境后，在仓库根目录执行。示例会占用本机 TCP 端口 18080–18082。

```sh
moon update
moon build --target native cmd/moonharness examples/fixture
moon run --target native cmd/moonharness -- validate --config examples/multi-service/config.json
moon run --target native cmd/moonharness -- plan --config examples/multi-service/config.json
moon run --target native cmd/moonharness -- run --config examples/multi-service/config.json -- _build/native/debug/build/examples/fixture/fixture.exe smoke
moon run --target native cmd/moonharness -- report --latest
```

MoonBit Native 构建产物使用 `.exe` 后缀，包括 Linux。示例启动 Auth、Storage 和 API 三个进程。Auth 和 Storage 可同时启动，API 等待两者就绪。Smoke 进程请求 API 的 `/summary` 并验证它确实组合了两个上游响应。启动计划是 `[["auth","storage"],["api"]]`，服务回收顺序是 API、Storage、Auth。

运行后，CLI 打印报告路径。`.moonharness/<run-id>/` 包含 report.json、events.jsonl、services.json 和每个进程的两路日志。服务和场景可以通过 MOONHARNESS_FIXTURE_DIR 共享临时数据，回收后目录自动移除。退出状态为 0 表示成功，1 表示会话失败，2 表示调用、输入或报告写入错误。省略外部命令会在服务全部就绪之后立即结束会话。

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
