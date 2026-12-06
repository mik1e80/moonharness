///|
const LogLimit = 1_048_576

///|
const SessionLogLimit = 67_108_864

///|
fn stream_log_limit(children : Int32) -> Int32 {
  LogLimit.min(SessionLogLimit / (children * 2))
}

///|
priv struct Child {
  process : @process.Process
  group_handle : Int32
  drains : Array[@async.Task[String]]
}

///|
async fn capture(
  input : @process.ReadFromProcess,
  output : @fs.File,
  limit~ : Int32 = LogLimit,
  secrets~ : Array[Bytes] = [],
) -> String {
  let mut kept = 0
  let mut truncated = false
  let mut write_failed = false
  let filter = {
    secrets,
    pending: b"",
    lookahead: secrets.get(0).map(value => value.length()).unwrap_or(1),
  }
  for ;; {
    let incoming = input.read_some(max_len=8192)
    if write_failed || truncated {
      if incoming is None {
        break
      }
      continue
    }
    let chunk = filter.redact(
      incoming.unwrap_or(b"")[:],
      at_eof=incoming is None,
    )
    let size = (limit - kept).min(chunk.length())
    if size > 0 && !write_failed {
      let written = try {
        output.write_at(chunk[:size], position=kept.to_int64())
        true
      } catch {
        _ => false
      }
      if written {
        kept += size
      } else {
        write_failed = true
      }
    }
    if size < chunk.length() {
      truncated = true
    }
    if incoming is None {
      break
    }
  }
  if write_failed {
    "write_error"
  } else if truncated {
    "truncated"
  } else {
    "complete"
  }
}

///|
async fn start_child(
  group : @async.TaskGroup[Unit],
  program : String,
  args : Array[String],
  cwd : String?,
  prefix : String,
  shutdown_deadline : Ref[Int64?],
  log_limit : Int32,
  register : (Child) -> Unit,
  resources : Array[() -> Unit],
  fixture_directory : String,
  run_id : String,
  port_file? : String,
  inherited~ : Map[String, String]?,
  log_secrets~ : Array[Bytes],
  overrides~ : Map[String, String] = Map([]),
  before_spawn~ : () -> Unit raise,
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
  let extra_env = match inherited {
    Some(values) => values.copy()
    None => Map([])
  }
  for key, value in overrides {
    extra_env[key] = value
  }
  extra_env["MOONHARNESS_FIXTURE_DIR"] = fixture_directory
  extra_env["MOONHARNESS_RUN_ID"] = run_id
  if port_file is Some(path) {
    extra_env["MOONHARNESS_READY_PORT_FILE"] = path
  }
  @async.protect_from_cancel(async fn() {
    before_spawn()
    let process = @process.spawn(
      group,
      program,
      args,
      cwd?=working,
      extra_env~,
      inherit_env=inherited is None,
      stdout=stdout_target,
      stderr=stderr_target,
      cancel_handler=pid => {
        match shutdown_deadline.val {
          Some(deadline) if deadline > @async.now() =>
            @process.graceful_cancel(timeout=remaining_ms(deadline))(pid)
          _ => @process.hard_cancel()(pid)
        }
      },
      no_wait=true,
    )
    // The async backend cannot collect the direct child until its task runs.
    // Open the handle before this coroutine next yields.
    let group_handle = open_group_handle(process.pid)
    if group_handle >= 0 {
      resources.push(() => close_group_handle(group_handle))
    }
    let drains = [
      group.spawn(
        async fn() {
          capture(stdout, output, limit=log_limit, secrets=log_secrets)
        },
        no_wait=true,
        allow_failure=true,
      ),
      group.spawn(
        async fn() {
          capture(stderr, errors, limit=log_limit, secrets=log_secrets)
        },
        no_wait=true,
        allow_failure=true,
      ),
    ]
    let child = { process, group_handle, drains, }
    register(child)
    child
  })
}

///|
async fn Child::stop(
  self : Child,
  grace_deadline : Int64,
  hard_deadline : Int64,
) -> Int32? {
  stop_process(self.process, self.group_handle, grace_deadline, hard_deadline)
}

///|
async fn Child::log_status(self : Child, deadline : Int64) -> String {
  let status = @async.with_timeout_opt(remaining_ms(deadline), async fn() {
    let mut truncated = false
    for drain in self.drains {
      match drain.wait() {
        "write_error" => return "write_error"
        "truncated" => truncated = true
        _ => ()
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
