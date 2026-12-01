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
| ready.port | 1–65535 |
| ready.path | HTTP 请求路径，默认 / |
| ready.status | HTTP 期望状态码，默认 200，范围 100–599 |
| ready.timeout_ms | 默认 10000，范围 1–600000 |
| limits.max_parallel | 默认 4，范围 1–64 |
| limits.startup_timeout_ms | 默认 30000，范围 1–600000 |
| limits.shutdown_grace_ms | 默认 3000，范围 1–30000 |
| limits.scenario_timeout_ms | 默认 60000，范围 1–3600000 |

相对 cwd 以启动 CLI 时的当前目录为基准。程序的查找遵循平台与进程库的可执行文件查找规则。依赖和配置诊断包含 JSON 字段路径。validate 和 plan 不执行配置中的程序。

[JSON Schema](config.schema.json) 可用于编辑器提示。服务名唯一性、依赖目标、环和实际目录由 MoonHarness 校验。
