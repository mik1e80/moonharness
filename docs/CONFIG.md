# 配置 v1

配置为 UTF-8 JSON，须包含整数 version（固定为 1）和 services（1–256 项）。CLI 限制输入文件为 1 MiB 的普通本地文件；v0.1.7 候选拒绝末级符号链接或重解析点、非普通文件及读取期间的大小变化。配置路径及其父目录仍须可信。未知字段报错。当前主分支拒绝同一对象内重复的键，包括转义解码后相同的键。v0.1.4 及更早版本遇到重复键时保留最后一个值。

| 字段 | 规则 |
| --- | --- |
| services[].name | 1–64 个 ASCII 小写字母、数字、连字符或下划线，唯一 |
| services[].program | 非空字符串，本地程序名或路径 |
| services[].args | 参数数组，最多 256 项，默认空 |
| services[].cwd | 可选工作目录，CLI 检查目录存在 |
| services[].depends_on | 数组，默认空。目标必须存在，不允许自依赖、重复或环 |
| services[].ready | 省略时检查直接子进程仍在运行。指定时需要 kind 和 port |
| ready.kind | tcp 或 http |
| ready.host | 仅 127.0.0.1 或 ::1，默认 127.0.0.1 |
| ready.port | 1–65535 或自 v0.1.6 起使用 "auto"。同一配置中，固定就绪端点 (host, port) 必须唯一，TCP 与 HTTP 也不能共用同一端点 |
| ready.path | HTTP 请求路径，默认 / |
| ready.status | HTTP 期望状态码，默认 200，范围 100–599 |
| ready.timeout_ms | 默认 10000，范围 1–600000 |
| limits.max_parallel | 默认 4，范围 1–64 |
| limits.startup_timeout_ms | 默认 30000，范围 1–600000 |
| limits.shutdown_grace_ms | 默认 3000，范围 1–30000 |
| limits.scenario_timeout_ms | 默认 60000，范围 1–3600000 |

相对 cwd 以启动 CLI 时的当前目录为基准。程序的查找遵循平台与进程库的可执行文件查找规则。依赖和配置诊断包含 JSON 字段路径。validate 和 plan 不执行配置中的程序。

[JSON Schema](config.schema.json) 可用于编辑器提示。服务名唯一性、固定就绪端点唯一性、依赖目标、环和实际目录由 MoonHarness 校验。省略 host 时按 127.0.0.1 检查。同一端口可分别用于 127.0.0.1 和 ::1。未配置 ready 的服务不占用探测端点。

## 0.1.4 的就绪与截止规则

`ready.timeout_ms` 是单服务全部探测的共享预算。连接失败或 HTTP 状态不匹配后间隔 25 ms 重试。HTTP 首次请求可以使用全部剩余预算，过半仍未就绪时再启动一条探测任务，最多有两个并行请求。任一成功或到达期限就取消剩余任务。就绪路径应允许重复 GET。IPv6 地址填 `::1`，客户端以数值地址直连，Host 头使用方括号。IPv6 探测读取至 HTTP/1.0 或 1.1 响应头结束，最多 64 KiB。

全局启动时间从调度开始计算。探针完成时间不晚于全局截止时间即可记为就绪，即使调度器稍后才读取结果。截止后完成的探针不会记为就绪。极短预算可能不足以创建进程，不能保证成功。

## 动态端口（自 v0.1.6 起）

将 TCP 或 HTTP 的 `ready.port` 写为 `"auto"`。MoonBit 类型接口用端口 0 表示同一语义，JSON 数字 0 仍无效。每个服务支持一个就绪端口。服务需自行绑定配置的回环地址和端口 0，保持监听，将操作系统分配的十进制端口写入同目录临时文件，再原子重命名到环境变量 `MOONHARNESS_PORT_FILE` 指定的位置。等待文件和探测共用就绪期限。

下游可通过 `MOONHARNESS_DEP_<服务名>` 读取直接依赖的端口，场景可读取全部已就绪的 TCP 和 HTTP 服务端口。服务名保留原样，含连字符时请用语言的环境变量 API 读取。端口文件会随会话临时目录清理。固定端口仍需调用者保证独占。

```sh
moon build --target native cmd/moonharness examples/fixture
moon run --target native cmd/moonharness -- run --config examples/auto.json -- _build/native/debug/build/examples/fixture/fixture.exe smoke auto
```
