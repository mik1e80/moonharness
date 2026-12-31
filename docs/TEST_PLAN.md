# 关键验证

从仓库根目录执行以下命令：

```sh
moon check --target native --deny-warn
moon fmt --check
moon test --target wasm-gc --package mik1e80/moonharness --file graph_test.mbt
moon build --target native cmd/moonharness examples/fixture
moon test --target native --package mik1e80/moonharness/cmd/moonharness --file report_wbtest.mbt
moon run --target native tests/reliability -- --concurrent-only
moon run --target native tests/e2e
```

| 必要路径 | 验证 |
| --- | --- |
| CLI 输入 | 空场景程序与无效 cwd 返回退出码 2，错误保留用户输入位置。版本信息在构建时从 moon.mod 嵌入 |
| 配置与图 | 严格字段、重复键与转义等价键、层级、逆序回收、环路径和传递影响 |
| 成功会话 | 双依赖就绪门控、HTTP 业务结果、报告、逆拓扑退出 |
| 启动失败 | auth 根因明确、API blocked、已启动服务退出 |
| 就绪超时 | 记录 storage/readiness，已启动服务退出 |
| 运行中崩溃 | 场景被回收，记录 storage 非零退出 |

并发专项在空临时目录启动两个 CLI，两个场景都要等各自服务在指定的 `cwd` 写出标记，且两个标记都存在才能完成。验证两个独立报告和 `max_parallel=1` 下的启动顺序。Windows CI 同时检查 Native 警告、格式、Wasm GC 配置与图测试，以及重新生成的模块清单和接口文件是否有差异。可靠性任务包含并发冷启动和 100 轮启动回收。另有 Windows 作业错误诊断、CLI、产物发布和端到端测试。Linux 进程组验证仍单独执行。

端到端夹具直接绑定 127.0.0.1:0，持有监听并在每次运行独立的临时目录中原子发布端口文件。测试进程保留每个就绪探测入口的监听，通过端口文件向实际服务发起 TCP 或 HTTP 检查。整个过程中无需释放并重新绑定同一端口。超时场景单独持有一个不响应请求的 HTTP 监听器。手工示例继续使用 18080–18082。

Windows Native 已完成这组本地验证。GitHub Actions 在 Linux 运行同一组关键验证并归档 JSON 报告。验证范围不包括异常断电和由程序主动脱离进程组的情况。

Windows 上执行 `moon run --target native tests/reliability -- --windows-jobs`。测试先读取并确认后代 PID 存活，再分别模拟服务崩溃、场景超时和 CLI 被强制终止，检查后代退出。强制终止时不要求生成报告。

macOS CI 使用 macos-15 运行 Native 构建、CLI 和产物测试、并发冷启动及端到端场景。进程组与 Job Object 专项分别在 Linux、macOS 和 Windows 运行。

Linux 进程组专项验证

```sh
moon build --target native cmd/moonharness
moon run --target native tests/process_group
```

专项测试创建两层后代，并在就绪超时、场景超时、组长崩溃、SIGINT 和 SIGTERM 后检查后代 PID 从 /proc 消失，同时验证退出状态与报告。

追加的关键验证包括日志写入故障、报告原子发布故障、events.jsonl 或 services.json 发布失败时不生成完成报告、路径校验、参数原样传递、日志截断和 100 次连续启动、回收与发布。Linux 的重复运行检查每轮回收后 PID 消失，Linux 进程组专项另外验证多层后代。

```sh
moon test --target native --package mik1e80/moonharness/runtime --file artifacts_wbtest.mbt
moon run --target native tests/reliability -- --check-proc
```

[v0.1.0 的 Linux CI](https://github.com/mik1e80/moonharness/actions/runs/46644603790) 通过了首版检查，未包含 v0.1.2 新增的报告选择测试。该次运行归档三服务及进程组验证的 JSON 报告。[可运行示例](../examples/README.md) 提供单服务、三服务和故障回滚的命令，其中单服务和故障回滚已在 Windows Native 上分别验证预期退出状态、根因、阻断和回收。

v0.1.7 候选的 report_wbtest 覆盖损坏的最新报告、旧版与当前 v1 报告的字段类型、16 MiB 大小上限、目录和 POSIX 符号链接/FIFO 拒绝，以及实际打开文件的大小或类型发生变化时失败，probe_wbtest 覆盖 503 和缺失或非法的端口文件。tests/e2e 增加动态端口传递、场景非零退出、超时、依赖崩溃取消和双流日志计数。tests/process_group 在 Linux 和 macOS 分别检查就绪超时、场景超时、服务崩溃、SIGINT 和 SIGTERM。
