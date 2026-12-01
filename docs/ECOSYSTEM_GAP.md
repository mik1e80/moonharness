# MoonHarness 的生态增量

| 项目 | 已有能力与关系 |
| --- | --- |
| [moon test](https://docs.moonbitlang.com/en/stable/) | MoonBit 包级测试。仓库用它验证图与配置。 |
| [mizchi/pkspec](https://github.com/mizchi/pkspec) | 公开 README 说明了后台进程、readyProbe、portEnv、生命周期钩子和临时工作目录。README 的安装示例展示 v0.4.0。 |
| [moonbitlang/async/process](https://mooncakes.io/docs/moonbitlang/async/process) | MoonHarness 直接复用 spawn、wait、try_wait、cancel、重定向和优雅取消。 |
| [chensuiyi/subproc 0.1.0](https://mooncakes.io/docs/chensuiyi/subproc%400.1.0) | 发布说明列出了进程启动、等待和资源采样。本项目仅将它作为架构参考，依赖由已选异步库提供。 |
| [Docker Compose](https://docs.docker.com/compose/how-tos/startup-order/) | 跨生态参考。Compose 把依赖启动、健康与回收顺序作为服务运行模型。 |

MoonHarness 的增量是把服务依赖边、就绪门控、传递影响和逆向回收组织成一套可复用的 MoonBit 运行模型。示例相同的 API 节点既受两个上游门控，也会在 auth 崩溃时出现在报告的 affected 中。图可独立用于代码内的校验和规划。

源码核对基于 pkspec 的公开提交 f902797。其 [background.mbt](https://github.com/mizchi/pkspec/blob/f90279705565c0fb85edf044c8b0c14095cbc988/src/executor/background.mbt#L161) 按声明逐个启动背景进程并等待就绪，通过 portEnv 注入端口，失败时记录背景进程原因。其 [hooks.mbt](https://github.com/mizchi/pkspec/blob/f90279705565c0fb85edf044c8b0c14095cbc988/src/executor/hooks.mbt#L22) 负责作用域钩子、环境合并及输出捕获。在所核对的背景进程路径中，未发现服务级依赖 DAG 或传递下游诊断。该版本采用 MIT 许可证，项目未复制其源码。
