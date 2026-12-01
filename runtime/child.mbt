///|
const LogLimit = 1_048_576

///|
priv struct Child {
  process : @process.Process
  drains : Array[@async.Task[Bool]]
}

///|
async fn capture(input : @process.ReadFromProcess, output : @fs.File) -> Bool {
  let mut kept = 0
  let mut truncated = false
  while input.read_some(max_len=8192) is Some(chunk) {
    let size = (LogLimit - kept).min(chunk.length())
    if size > 0 {
      output.write_at(chunk[:size], position=kept.to_int64())
      kept += size
    }
    if size < chunk.length() {
      truncated = true
    }
  }
  truncated
}

///|
async fn start_child(
  group : @async.TaskGroup[Unit],
  program : String,
  args : Array[String],
  cwd : String?,
  prefix : String,
  grace : Int32,
) -> Child {
  let (stdout, stdout_target) = @process.read_from_process()
  group.add_defer(() => stdout.close())
  defer stdout_target.close()
  let (stderr, stderr_target) = @process.read_from_process()
  group.add_defer(() => stderr.close())
  defer stderr_target.close()
  let output = @fs.open(
    prefix + ".stdout.log",
    mode=WriteOnly,
    create_mode=CreateNew,
    permission=0o600,
  )
  group.add_defer(() => output.close())
  let errors = @fs.open(
    prefix + ".stderr.log",
    mode=WriteOnly,
    create_mode=CreateNew,
    permission=0o600,
  )
  group.add_defer(() => errors.close())
  let working = match cwd {
    None => None
    Some(path) => Some(@fs.realpath(path)[:])
  }
  let process = @process.spawn(
    group,
    program,
    args,
    cwd?=working,
    stdout=stdout_target,
    stderr=stderr_target,
    cancel_handler=@process.graceful_cancel(timeout=grace),
    no_wait=true,
  )
  let drains = [
    group.spawn(
      async fn() { capture(stdout, output) },
      no_wait=true,
      allow_failure=true,
    ),
    group.spawn(
      async fn() { capture(stderr, errors) },
      no_wait=true,
      allow_failure=true,
    ),
  ]
  { process, drains, }
}

///|
async fn Child::stop(self : Child, grace : Int32) -> Int32? {
  self.process.cancel()
  @async.with_timeout_opt(grace + 2000, () => self.process.wait())
}

///|
async fn Child::log_status(self : Child) -> String {
  let status = @async.with_timeout_opt(500, async fn() {
    let mut truncated = false
    for drain in self.drains {
      if drain.wait() {
        truncated = true
      }
    }
    if truncated {
      "truncated"
    } else {
      "complete"
    }
  }) catch {
    _ => return "write_error"
  }
  status.unwrap_or("drain_timeout")
}
