///|
extern "c" fn signal_group(pid : Int32, action : Int32) -> Int32 = "moonharness_signal_group"

///|
extern "c" fn enable_subreaper() -> Int32 = "moonharness_enable_subreaper"

///|
extern "c" fn reap_group_child(pid : Int32) -> Int32 = "moonharness_reap_group_child"

///|
fn enable_orphan_reaping() -> Unit raise {
  guard @async.platform is Linux else { return }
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
  if @async.platform is MacOS {
    // Darwin has no setsid executable. List-form exec preserves argv and PID.
    let launcher = "POSIX::setsid() >= 0 or die $!; exec { $ARGV[0] } @ARGV or die $!"
    ("/usr/bin/perl", ["-MPOSIX", "-e", launcher, "--", program, ..args])
  } else if @async.platform is Linux {
    ("setsid", ["--", program, ..args])
  } else {
    (program, args)
  }
}

///|
fn group_exists(pid : Int32, action : Int32) -> Bool raise {
  match signal_group(pid, action) {
    0 => true
    1 => false
    errno => fail("process group \{pid}, action \{action}: errno \{-errno}")
  }
}

///|
async fn wait_for_group(process : @process.Process, timeout : Int32) -> Bool {
  let pid = process.pid
  let gone = @async.with_timeout_opt(timeout, async fn() {
    for ;; {
      // waitpid must never consume a status owned by moonbitlang/async.
      if @async.platform is Linux && process.try_wait() is Some(_) {
        for ;; {
          match reap_group_child(pid) {
            0 => break
            1 => ()
            errno => fail("reaping process group \{pid}: errno \{-errno}")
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
async fn stop_process(process : @process.Process, grace : Int32) -> Int32? {
  if @async.platform is Windows {
    process.cancel()
    return @async.with_timeout_opt(grace + 2000, () => process.wait())
  }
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
