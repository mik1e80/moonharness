# 兼容性

配置和依赖图可在 MoonBit Native 与 Wasm GC 使用。CLI、运行时与示例需要 Native 和平台 C 工具链。当前源码要求 moonc 1.0.0-rc3 或更高版本。Windows x64 本地验证及 CI 基线为 Moon CLI 0.1.20261218（6ec65ea）和 moonc 1.0.0-rc3+59b6157b9。Ubuntu 由仓库 CI 验证，结果见 Actions。Linux 运行入口需要 PATH 中提供 util-linux 的 setsid，回收要求当前用户能向组内进程发信号。Linux CLI 启用子进程托管，直接回收本次进程组中被重新托管的孤儿后代。独立的嵌入程序可以通过 runtime.run 的 reap_orphans 选项启用进程级托管。macOS 由独立 CI 任务检查。

运行时固定依赖 moonbitlang/async 0.22.1。探测限定数值环回地址。示例需要本机可用 TCP 端口 18080、18081、18082。

## 平台证据

| 平台 | 已验证范围 |
| --- | --- |
| Ubuntu 24.04 x86-64 | v0.1.5 [原生 CI](https://github.com/mik1e80/moonharness/actions/runs/50467946968) 和 [Linux 打包](https://github.com/mik1e80/moonharness/actions/runs/50467946995)。 |
| Debian 13 x86-64 | v0.1.3 质量评估复核了公开二进制。报告记录 ELF 最高 glibc 符号版本为 GLIBC_2.34。其他发行版仍需实测。 |
| Windows x64 | v0.1.4 已通过 [Mooncakes 独立项目导入验证](ACCEPTANCE.md)。v0.1.5 覆盖 Windows Job Object 回收和初始化错误诊断。没有 Windows 正式包。 |
| macOS | macos-15 CI 包含 Native 构建、CLI、产物、并发启动和端到端测试。v0.1.6 开发版要求 `/usr/bin/perl` 提供 POSIX::setsid，按进程组清理后代。孤儿由系统接管。 |

## Windows 进程树

自 v0.1.5 起，Windows CLI 在创建服务前加入专用 Job Object，CLI 退出时由系统关闭其句柄并终止作业内剩余进程。每个服务和场景另有独立作业，清理时先停止直接进程，再终止作业内的剩余进程，并等待活动进程计数归零。外层作业覆盖子进程启动到加入独立作业之间的短暂窗口。强制结束 CLI 时不保证报告完整。若宿主限制嵌套作业，诊断会列出实际失败的调用（OpenProcess、CreateJobObjectW、SetInformationJobObject 或 AssignProcessToJobObject）和 Windows 错误码。

嵌入式 `runtime.run` 不改变宿主进程的作业归属，只使用独立子作业。进程创建和分配作业之间已经启动的后代可能未被纳入，要求完整树回收的调用方应使用独立 CLI。已发布的 v0.1.4 未包含这项改动。

已发布的 Linux CLI 提供同进程组内的后代回收；未发布的 v0.1.6 开发版将该边界扩展至 macOS（孤儿由系统接管），Windows 的 Job Object 边界如上。正式 GitHub 二进制/源码包仍为 v0.1.5，Mooncakes 已验证版本仍为 v0.1.4，均不包含尚未发布的 v0.1.6 改动。配置和程序须可信。无法绑定 IPv6 环回时测试会明确输出 SKIP，设置 `MOONHARNESS_REQUIRE_IPV6=1` 可要求绑定必须成功。
