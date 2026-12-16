# 兼容性

配置和依赖图可在 MoonBit Native 与 Wasm GC 使用。CLI、运行时与示例需要 Native 和平台 C 工具链。Windows x64 已用 Moon CLI 0.1.20261023 做本地编译及四个生命周期验证。Ubuntu 由仓库 CI 验证，结果见 Actions。Linux 运行入口需要 PATH 中提供 util-linux 的 setsid，回收要求当前用户能向组内进程发信号。Linux CLI 启用子进程托管，直接回收本次进程组中被重新托管的孤儿后代。独立的嵌入程序可以通过 runtime.run 的 reap_orphans 选项启用进程级托管。macOS 尚未验证。

运行时固定依赖 moonbitlang/async 0.22.1。探测限定数值环回地址。示例需要本机可用 TCP 端口 18080、18081、18082。

## 平台证据

| 平台 | 已验证范围 |
| --- | --- |
| Ubuntu 24.04 x86-64 | v0.1.4 [原生 CI](https://github.com/mik1e80/moonharness/actions/runs/49796731126) 和 [Linux 打包](https://github.com/mik1e80/moonharness/actions/runs/49796731085)。 |
| Debian 13 x86-64 | v0.1.3 质量评估复核了公开二进制。报告记录 ELF 最高 glibc 符号版本为 GLIBC_2.34。其他发行版仍需实测。 |
| Windows x64 | v0.1.4 已通过 [Mooncakes 独立项目导入验证](ACCEPTANCE.md)。开发期间使用 RC1 在本地验证 TCP、HTTP、低预算及直接子进程回收。没有 Windows 正式包。 |
| macOS | 未验证。 |

仅 Linux 提供同进程组内的后代回收。配置和程序须可信。无法绑定 IPv6 环回时测试会明确输出 SKIP，设置 `MOONHARNESS_REQUIRE_IPV6=1` 可要求绑定必须成功。
