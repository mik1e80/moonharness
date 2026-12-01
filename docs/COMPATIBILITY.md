# 兼容性

配置和依赖图可在 MoonBit Native 与 Wasm GC 使用。CLI、运行时与示例需要 Native 和平台 C 工具链。Windows x64 已用 Moon CLI 0.1.20261023 做本地编译及四个生命周期验证。Ubuntu 由仓库 CI 验证，结果见 Actions。Linux 运行入口需要 PATH 中提供 util-linux 的 setsid，回收依赖同组进程可被当前用户发信号，以及系统的 init 及时回收孤儿退出状态。macOS 尚未验证。

运行时固定依赖 moonbitlang/async 0.22.1。探测限定数值环回地址。示例需要本机可用 TCP 端口 18080、18081、18082。
