# MoonHarness 项目申报说明

**项目方向**　MoonBit 原生多进程集成测试编排。

**开源仓库**　[github.com/mik1e80/moonharness](https://github.com/mik1e80/moonharness) · Apache-2.0

## 问题与价值

集成测试经常依赖多个程序。手动启动、检查就绪和清理容易产生环境差异，某个依赖失败时也很难判断哪些服务受到影响。MoonHarness 用一份 JSON 描述服务和依赖，将启动顺序、终止策略及诊断纳入同一套运行模型。

## 当前成果与技术路线

MoonBit 核心实现稳定分层的依赖 DAG、环路径诊断、有界就绪调度和传递故障分析。Native 运行时复用 moonbitlang/async，执行 TCP 与 HTTP 就绪检查、外部测试命令及逆拓扑回收。会话隔离临时测试数据，输出分流限额日志、JSONL 事件、服务快照与 JSON 报告。CLI 提供 validate、plan、run、report。

## 生态增量与验证

与包级测试及已有后台进程工具互补，核心贡献是可复用的服务依赖图和面向下游的故障诊断。参考 pkspec 的公开能力和 Docker Compose 的依赖生命周期设计。原生三服务案例已验证 HTTP 正常链路、依赖启动失败、就绪超时和运行中崩溃，Linux CI 重放关键场景，并验证进程组回收、I/O 故障和 100 次连续运行。

## 边界与后续

面向受信任的本地程序。Linux 回收同组后代，Windows CLI 使用 Job Object；v0.1.6 开发版增加动态端口与 macOS 同组清理，尚未发布。后续工作是扩展端点协议及平台分发。
