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
  streams : Array[StreamStats]
}

///|
priv struct StreamStats {
  mut kept : Int32
  mut dropped : Int64
  mut error : String?
  mut finished : Bool
}

///|
fn stream_stats() -> StreamStats {
  { kept: 0, dropped: 0L, error: None, finished: false, }
}

///|
fn StreamStats::snapshot(self : StreamStats) -> Json {
  let fields : Map[String, Json] = {
    "written_bytes": Json(self.kept),
    "discarded_bytes": Json::number(self.dropped.to_double()),
    "truncated": Json(self.dropped > 0L),
    "drained": Json(self.finished),
  }
  json_optional(fields, "error", self.error)
  Json::object(fields)
}

///|
fn Child::logs(self : Child) -> Json {
  { "stdout": self.streams[0].snapshot(), "stderr": self.streams[1].snapshot() }
}

///|
async fn capture(
  input : @process.ReadFromProcess,
  output : @fs.File,
  stats : StreamStats,
) -> Bool {
  while input.read_some(max_len=8192) is Some(chunk) {
    let size = if stats.error is Some(_) {
      0
    } else {
      (LogLimit - stats.kept).min(chunk.length())
    }
    if size > 0 {
      try {
        output.write_at(chunk[:size], position=stats.kept.to_int64())
        stats.kept += size
      } catch {
        e => {
          stats.error = Some("\{e}")
          stats.dropped += size.to_int64()
        }
      }
    }
    stats.dropped += (chunk.length() - size).to_int64()
  }
  stats.finished = true
  if stats.error is Some(message) {
    fail(message)
  }
  stats.dropped > 0L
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
    let streams = [stream_stats(), stream_stats()]
    let drains = [
      group.spawn(
        async fn() { capture(stdout, output, streams[0]) },
        no_wait=true,
        allow_failure=true,
      ),
      group.spawn(
        async fn() { capture(stderr, errors, streams[1]) },
        no_wait=true,
        allow_failure=true,
      ),
    ]
    let child = { process, drains, job, streams, }
    register(child)
    // Alive must refer to the managed group, not the Darwin launcher.
    if @async.platform is MacOS {
      while process.try_wait() is None && !group_exists(process.pid, 0) {
        @async.sleep(1)
      }
    }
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
    let mut failed = false
    for i, drain in self.drains {
      let cut = drain.wait() catch {
        e => {
          if @async.is_being_cancelled() {
            raise e
          }
          if self.streams[i].error is None {
            self.streams[i].error = Some("\{e}")
          }
          failed = true
          false
        }
      }
      if cut {
        truncated = true
      }
    }
    if failed {
      "write_error"
    } else if truncated {
      "truncated"
    } else {
      "complete"
    }
  }) catch {
    _ => return "write_error"
  }
  status.unwrap_or("drain_timeout")
}
