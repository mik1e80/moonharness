///|
async test "Linux group operations reject a visible replacement leader" {
  guard has_linux_groups() else { return }
  @async.with_task_group(async fn(group) {
    let worker = @process.spawn(group, "/bin/sleep", ["10"], no_wait=true)
    defer worker.cancel()
    // Model a recycled numeric PID by passing a valid live PID with the
    // ownership bit that the runtime sets only after collecting its child.
    assert_true(signal_group(worker.pid, -1, 0, true) < 0)
    assert_true(reap_group_child(worker.pid) < 0)
    assert_eq(worker.try_wait(), None)
  })
}

///|
async test "Linux pidfd still addresses the process group after leader exit" {
  guard has_linux_groups() else { return }
  @async.with_task_group(async fn(group) {
    let worker = @process.spawn(group, "setsid", [
      "--", "/bin/sh", "-c", "/bin/sleep 5 & exit 23",
    ])
    let handle = open_group_handle(worker.pid)
    defer close_group_handle(handle)
    let status = worker.wait()
    // Shut down the worker's group even on runners with older kernels.
    let signalled = signal_group(worker.pid, handle, 2, true)
    assert_eq(status, 23)
    if handle >= 0 {
      assert_eq(signalled, 0)
      println("PASS pidfd signalled a group after collecting its leader")
    } else {
      println("SKIP pidfd group signalling is unavailable on this kernel")
    }
  })
}
