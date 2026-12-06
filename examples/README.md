# 可运行示例

在仓库根目录执行：

```sh
moon update
moon build --target native cmd/moonharness examples/fixture
```

| 示例 | 运行结果 |
| --- | --- |
| [单服务](basic/config.json) | 无需占用端口。启动 worker、确认进程存活后立即回收。退出状态为 0。 |
| [三服务](multi-service/config.json) | Auth、Storage 和 API 使用内核分配的环回端口，场景命令验证一次真实 HTTP 请求。见 [README 的运行步骤](../README.md#快速体验)。 |
| [故障回滚](failure-recovery/config.json) | auth 启动后主动退出，api 被阻止启动，独立的 worker 被回收。退出状态为 1。 |

```sh
moon run --target native cmd/moonharness -- run --config examples/basic/config.json
moon run --target native cmd/moonharness -- run --config examples/failure-recovery/config.json
moon run --target native cmd/moonharness -- report --latest
```

故障回滚命令打印报告路径。该目录中的 report.json 记录根因服务 auth 及受影响的 api，services.json 列出 api 的 blocked 状态与 worker 的 stopped 状态，events.jsonl 保留事件顺序。服务日志与这些文件存放在同一目录。

要连续执行多个场景，准备一个 JSON 数组，元素为命令及参数组成的字符串数组。运行 `moon run --target native cmd/moonharness -- run --config examples/multi-service/config.json --scenarios commands.json`。每个场景使用独立的服务和报告目录。
