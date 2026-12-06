///|
extern "c" fn has_linux_groups() -> Bool = "moonharness_has_linux_groups"

///|
extern "c" fn open_group_handle(pid : Int32) -> Int32 = "moonharness_open_group_handle"

///|
extern "c" fn close_group_handle(fd : Int32) -> Unit = "moonharness_close_group_handle"

///|
extern "c" fn signal_group(
  pid : Int32,
  fd : Int32,
  action : Int32,
  leader_reaped : Bool,
) -> Int32 = "moonharness_signal_group"

///|
extern "c" fn enable_subreaper() -> Int32 = "moonharness_enable_subreaper"

///|
extern "c" fn reap_group_child(pid : Int32) -> Int32 = "moonharness_reap_group_child"

///|
fn enable_orphan_reaping() -> Unit raise {
  guard has_linux_groups() else { return }
  let errno = enable_subreaper()
  guard errno == 0 else {
    fail("could not enable Linux child subreaper: errno \{errno}")
  }
}

///|
fn launch_command(
  program : String,
  args : Array[String],
) -> (String, Array[String]) {
  // The async backend spawns into our current group, so its child is not
  // already a group leader. setsid execs in place and preserves the child PID.
  if has_linux_groups() {
    ("setsid", ["--", program, ..args])
  } else {
    (program, args)
  }
}

///|
fn group_exists(
  pid : Int32,
  fd : Int32,
  action : Int32,
  leader_reaped : Bool,
) -> Bool raise {
  match signal_group(pid, fd, action, leader_reaped) {
    0 => true
    1 => false
    errno => fail("process group \{pid}, action \{action}: errno \{-errno}")
  }
}

///|
async fn wait_for_group(
  process : @process.Process,
  fd : Int32,
  timeout : Int32,
) -> Bool {
  let pid = process.pid
  let gone = @async.with_timeout_opt(timeout, async fn() {
    for ;; {
      // waitpid must never consume a status owned by moonbitlang/async.
      let leader_reaped = process.try_wait() is Some(_)
      if !group_exists(pid, fd, 0, leader_reaped) {
        break
      }
      if leader_reaped {
        for ;; {
          match reap_group_child(pid) {
            0 => break
            1 => ()
            errno => fail("reaping Linux process group \{pid}: errno \{-errno}")
          }
        }
      }
      if !group_exists(pid, fd, 0, leader_reaped) {
        break
      }
      @async.sleep(10)
    }
  })
  gone is Some(_)
}

///|
fn remaining_ms(deadline : Int64) -> Int32 {
  (deadline - @async.now()).max(1L).to_int()
}

///|
async fn stop_process(
  process : @process.Process,
  fd : Int32,
  grace_deadline : Int64,
  hard_deadline : Int64,
) -> Int32? {
  guard has_linux_groups() else {
    process.cancel()
    return @async.with_timeout_opt(remaining_ms(hard_deadline), () => {
      process.wait()
    })
  }
  let pid = process.pid
  let mut code = process.try_wait()
  let mut signalled = group_exists(pid, fd, 1, code is Some(_))
  if !signalled {
    // Interruptions can arrive before setsid has entered the new session.
    // Stop the launcher and check again if it had time to create a group.
    if code is Some(exit_code) {
      return Some(exit_code)
    }
    process.cancel()
    code = @async.with_timeout_opt(remaining_ms(hard_deadline), () => {
      process.wait()
    })
    guard code is Some(_) else { return None }
    signalled = group_exists(pid, fd, 1, true)
  }
  if signalled && !wait_for_group(process, fd, remaining_ms(grace_deadline)) {
    ignore(group_exists(pid, fd, 2, process.try_wait() is Some(_)))
    guard wait_for_group(process, fd, remaining_ms(hard_deadline)) else {
      fail("process group \{pid} still exists after SIGKILL")
    }
  }
  match code {
    Some(_) => code
    None =>
      @async.with_timeout_opt(remaining_ms(hard_deadline), () => process.wait())
  }
}
