# 兼容性

配置和依赖图可在 MoonBit Native 与 Wasm GC 使用。CLI、运行时与示例需要 Native 和平台 C 工具链。Windows x64 已用 Moon CLI 0.1.20261023 做本地编译及四个生命周期验证。Ubuntu 由仓库 CI 验证，结果见 Actions。Linux 运行入口需要 PATH 中提供 util-linux 的 setsid，回收要求当前用户能向组内进程发信号。Linux CLI 启用子进程托管，直接回收本次进程组中被重新托管的孤儿后代。独立的嵌入程序可以通过 runtime.run 的 reap_orphans 选项启用进程级托管。macOS 尚未验证。

运行时固定依赖 moonbitlang/async 0.22.1。探测限定数值环回地址。示例需要本机可用 TCP 端口 18080、18081、18082。
