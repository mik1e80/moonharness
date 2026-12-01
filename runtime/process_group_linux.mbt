///|
#cfg(platform="linux")
extern "c" fn signal_group(pid : Int32, action : Int32) -> Int32 = "moonharness_signal_group"

///|
#cfg(platform="linux")
extern "c" fn enable_subreaper() -> Int32 = "moonharness_enable_subreaper"

///|
#cfg(platform="linux")
extern "c" fn reap_group_child(pid : Int32) -> Int32 = "moonharness_reap_group_child"

///|
#cfg(platform="linux")
fn enable_orphan_reaping() -> Unit raise {
  let errno = enable_subreaper()
  guard errno == 0 else {
    fail("could not enable Linux child subreaper: errno \{errno}")
  }
}

///|
#cfg(platform="linux")
fn launch_command(
  program : String,
  args : Array[String],
) -> (String, Array[String]) {
  // The async backend spawns into our current group, so its child is not
  // already a group leader. setsid execs in place and preserves the child PID.
  ("setsid", ["--", program, ..args])
}

///|
#cfg(platform="linux")
fn group_exists(pid : Int32, action : Int32) -> Bool raise {
  match signal_group(pid, action) {
    0 => true
    1 => false
    errno => fail("process group \{pid}, action \{action}: errno \{-errno}")
  }
}

///|
#cfg(platform="linux")
async fn wait_for_group(process : @process.Process, timeout : Int32) -> Bool {
  let pid = process.pid
  let gone = @async.with_timeout_opt(timeout, async fn() {
    for ;; {
      // waitpid must never consume a status owned by moonbitlang/async.
      if process.try_wait() is Some(_) {
        for ;; {
          match reap_group_child(pid) {
            0 => break
            1 => ()
            errno => fail("reaping Linux process group \{pid}: errno \{-errno}")
          }
        }
      }
      if !group_exists(pid, 0) {
        break
      }
      @async.sleep(10)
    }
  })
  gone is Some(_)
}

///|
#cfg(platform="linux")
async fn stop_process(process : @process.Process, grace : Int32) -> Int32? {
  let pid = process.pid
  let mut code = process.try_wait()
  let mut signalled = group_exists(pid, 1)
  if !signalled {
    // Interruptions can arrive before setsid has entered the new session.
    // Stop the launcher and check again if it had time to create a group.
    if code is Some(exit_code) {
      return Some(exit_code)
    }
    process.cancel()
    code = @async.with_timeout_opt(grace + 2000, () => process.wait())
    guard code is Some(_) else { return None }
    signalled = group_exists(pid, 1)
  }
  if signalled && !wait_for_group(process, grace) {
    ignore(group_exists(pid, 2))
    guard wait_for_group(process, 2000) else {
      fail("process group \{pid} still exists after SIGKILL")
    }
  }
  match code {
    Some(_) => code
    None => @async.with_timeout_opt(2000, () => process.wait())
  }
}
