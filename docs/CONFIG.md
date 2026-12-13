# 配置 v1

配置为 UTF-8 JSON，须包含整数 version（固定为 1）和 services（1–256 项）。CLI 限制输入文件为 1 MiB 的普通本地文件。未知字段报错。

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
| ready.port | 1–65535。HTTP 启用 `verify_run_id` 时也可填 0 |
| ready.path | HTTP 请求路径，默认 / |
| ready.verify_run_id | 仅 HTTP，默认 false。为 true 时校验响应中的运行 ID |
| ready.status | HTTP 期望状态码，默认 200，范围 100–599 |
| ready.timeout_ms | 默认 10000，范围 1–600000 |
| limits.max_parallel | 默认 4，范围 1–64 |
| limits.startup_timeout_ms | 默认 30000，范围 1–600000 |
| limits.shutdown_grace_ms | 整个会话共用的进程退出宽限期，默认 3000，范围 1–30000 |
| limits.scenario_timeout_ms | 默认 60000，范围 1–3600000 |

相对 cwd 以启动 CLI 时的当前目录为基准。程序的查找遵循平台与进程库的可执行文件查找规则。依赖和配置诊断包含 JSON 字段路径。validate 和 plan 不执行配置中的程序。

[JSON Schema](config.schema.json) 可用于编辑器提示。服务名唯一性、依赖目标、环和实际目录由 MoonHarness 校验。
TCP/HTTP 探测端点在同一配置中不得重复。启动前会尝试连接端点，发现已有监听者时会报告 preflight 失败。此检查不能排除检查后到实际绑定之间的竞争。HTTP 探测可以设置 verify_run_id 为 true，此时被测服务需把环境变量 MOONHARNESS_RUN_ID 的值放入就绪响应的 X-MoonHarness-Run-Id 响应头。该标识仅用于确认会话归属。

支持动态端口的服务可以绑定端口 0，并在开始监听后把实际端口作为十进制文本写入 `MOONHARNESS_READY_PORT_FILE` 指定的文件。文件可省略结尾换行，也可使用一个 LF 或 CRLF 结尾。建议用同目录临时文件写完后再重命名，避免读到部分内容。该文件位于本次运行的 `MOONHARNESS_FIXTURE_DIR` 内，文件名为 `<服务名>.port`，同一会话中的依赖服务和场景也能读取它。MoonHarness 校验端口范围和 HTTP 运行 ID 后才标记服务就绪。
