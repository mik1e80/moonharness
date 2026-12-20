///|
priv suberror JobError {
  JobError(String)
}

///|
impl Show for JobError with fn output(self, logger) {
  let JobError(message) = self
  logger.write_string(message)
}

///|
const LogLimit = 1_048_576

///|
priv struct Child {
  job : Int64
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
      let written = try {
        output.write_at(chunk[:size], position=kept.to_int64())
        true
      } catch {
        _ => false
      }
      if !written {
        // Drain the pipe so that disk errors cannot stall the child.
        while input.read_some(max_len=8192) is Some(_) {
          ()
        }
        fail("captured log write failed")
      }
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
  register : (Child) -> Unit,
  resources : Array[() -> Unit],
  fixture_directory : String,
) -> Child {
  let (stdout, stdout_target) = @process.read_from_process()
  resources.push(() => stdout.close())
  defer stdout_target.close()
  let (stderr, stderr_target) = @process.read_from_process()
  resources.push(() => stderr.close())
  defer stderr_target.close()
  let output = @fs.open(
    prefix + ".stdout.log",
    mode=WriteOnly,
    create_mode=CreateNew,
    permission=0o600,
  )
  resources.push(() => output.close())
  let errors = @fs.open(
    prefix + ".stderr.log",
    mode=WriteOnly,
    create_mode=CreateNew,
    permission=0o600,
  )
  resources.push(() => errors.close())
  let working = match cwd {
    None => None
    Some(path) => Some(@fs.realpath(path)[:])
  }
  let (program, args) = launch_command(program, args)
  @async.protect_from_cancel(async fn() {
    let process = @process.spawn(
      group,
      program,
      args,
      cwd?=working,
      extra_env=Map([("MOONHARNESS_FIXTURE_DIR", fixture_directory)]),
      stdout=stdout_target,
      stderr=stderr_target,
      cancel_handler=@process.graceful_cancel(timeout=grace),
      no_wait=true,
    )
    // The async waiter owns the original Windows handle until completion.
    // Never yield between checking that waiter and opening the job handle.
    let attachment = if @async.platform is Windows {
      match (Ok(process.try_wait()) catch { error => Err(error) }) {
        Ok(Some(_)) => Ok(0L)
        Ok(None) => @winjob.attach(process.pid)
        Err(error) => Err("cannot verify child process: \{error}")
      }
    } else {
      Ok(0L)
    }
    let job = attachment.unwrap_or(0L)
    if job > 0L {
      resources.push(() => close_job(job))
    }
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
    let child = { process, drains, job, }
    register(child)
    if attachment is Err(message) {
      raise JobError(message)
    }
    child
  })
}

///|
async fn Child::stop(self : Child, grace : Int32) -> Int32? {
  let code = stop_process(self.process, grace)
  finish_job(self.job)
  code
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
