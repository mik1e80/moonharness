# 运行模型

1. 配置解析拒绝未知字段和越界值。建图为边建立正反向索引，并在每层按声明顺序处理 Kahn 队列。拓扑有剩余时沿剩余入边提取实际环。
2. 调度器以服务进程的启动和就绪为并发窗口。无依赖的服务可同时处于启动阶段，只有全部父节点标为 ready 的服务才可启动。实际就绪事件顺序取决于进程行为，计划和回收顺序由图决定。
3. Native 运行器复用 moonbitlang/async 的结构化并发、进程、文件、TCP 与 HTTP。它检查已启动进程的退出状态，支持全局启动截止时间和单服务就绪截止时间。每次 HTTP 探测读取响应头后关闭连接。
4. 启动或场景失败后，报告以首次观察到的失败为根因，记录所有传递依赖方。尚未启动的依赖方标记为 blocked，已经启动的依赖方标记为 affected。场景先停，已启动的服务随后按逆拓扑顺序取消、等待退出并排空日志。
5. Linux 使用 util-linux 的 setsid 建立以直接子进程 PID 为组 ID 的新组。回收向整组发送 SIGTERM，超过关闭宽限时发送 SIGKILL，并检查组消失。组长已经退出时仍检查其组。启动时先登记进程，再允许取消返回给调度器。收到 SIGINT 或 SIGTERM 时，会话完成清理后写出取消报告。
6. 每次运行创建独立目录。两个日志流各保留前 1 MiB，超出后仍持续读取，防止子进程堵塞。events.jsonl 和 services.json 每个文件各自通过临时文件发布，最后发布 report.json 作为完成标记。服务和场景通过 MOONHARNESS_FIXTURE_DIR 获取会话临时数据目录，清理后单独记录删除结果。事件具有单调递增的 sequence，timestamp_ms 是 Unix 毫秒的十进制字符串。

JSON 报告版本为 1。字段包括 run_id、success、events、可选 failure 和 scenario_exit_code。failure 包含 phase、message、可选 service 和 exit_code，以及拓扑有序的 affected 数组。停止与日志结果分别记录在 stopped、cleanup_failed 和 log_capture 事件。
