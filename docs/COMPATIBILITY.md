# 兼容性

配置和依赖图可在 MoonBit Native 与 Wasm GC 使用。CLI、运行时与示例需要 Native 和平台 C 工具链。Linux x86-64 和 Windows x64 由定向 CI 验证，使用 MoonBit `1.0.0-rc1+3c0520448`。Linux 运行入口需要 PATH 中提供 util-linux 的 setsid，回收要求当前用户能向组内进程发信号。Linux CLI 启用子进程托管，直接回收本次进程组中被重新托管的孤儿后代。独立的嵌入程序可以通过 runtime.run 的 reap_orphans 选项启用进程级托管。macOS 尚未验证。

运行时固定依赖 moonbitlang/async 0.22.1。探测限定数值环回地址。三服务示例由内核分配环回端口。
