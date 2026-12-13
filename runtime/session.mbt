///|
priv struct Session {
  graph : @harness.Graph
  config : @harness.Config
  directory : String
  fixture_directory : String
  run_id : String
  shutdown_deadline : Ref[Int64?]
  log_limit : Int32
  changes : @async.Queue[Unit]
  inherited : Map[String, String]?
  service_environment : Map[String, Map[String, String]]
  log_secrets : Array[Bytes]
  readiness_checks : Map[String, ReadinessCheck]
  service_spawn_timeouts_ms : Map[String, Int32]
  events : Array[Event]
  children : Array[Child?]
  resources : Array[() -> Unit]
  probes : Array[@async.Task[Result[Unit, ReadinessFailure]]?]
  mut scenario : Child?
  mut scenario_exit : Int32?
}

///|
fn Session::watch_exit(
  self : Session,
  group : @async.TaskGroup[Unit],
  child : Child,
) -> Unit {
  group.spawn_bg(no_wait=true, allow_failure=true, async fn() {
    defer ignore(self.changes.try_put(()))
    ignore(child.process.wait())
  })
}

///|
fn Session::crashed(self : Session, phase : String) -> Failure? raise {
  for i, child in self.children {
    if child is Some(child) && child.process.try_wait() is Some(code) {
      let name = self.config.services[i].name
      return Some(
        service_failure(
          self.graph,
          name,
          phase,
          "process exited",
          exit_code=code,
        ),
      )
    }
  }
  None
}

///|
priv suberror DependencyExited {
  DependencyExited(Failure)
}

///|
fn Session::check_before_spawn(self : Session, phase : String) -> Unit raise {
  if self.crashed(phase) is Some(failure) {
    raise DependencyExited(failure)
  }
}

///|
async fn Session::startup(
  self : Session,
  group : @async.TaskGroup[Unit],
) -> Failure? {
  let schedule = self.graph.schedule(self.config.limits.max_parallel)
  let deadline = @async.now() + self.config.limits.startup_timeout_ms.to_int64()
  while !schedule.complete() {
    if self.crashed("startup") is Some(failure) {
      return Some(failure)
    }
    for i, task in self.probes {
      if task is Some(task) && task.try_wait() is Some(ready) {
        let name = self.config.services[i].name
        if ready is Err(reason) {
          record(
            self.events,
            "readiness_failed",
            service=name,
            detail=reason.diagnostic(name).stringify(),
          )
          return Some(
            service_failure(self.graph, name, "readiness", reason.message()),
          )
        }
        self.probes[i] = None
        schedule.ready(i)
        record(self.events, "service_ready", service=name)
      }
    }
    let remaining = deadline - @async.now()
    if remaining <= 0 {
      return Some(startup_timeout(self.graph, self.events))
    }
    for i in schedule.dispatch() {
      let service = self.config.services[i]
      let budget = (deadline - @async.now()).to_int()
      if budget <= 0 {
        return Some(startup_timeout(self.graph, self.events))
      }
      let check = self.readiness_checks.get(service.name)
      if check is None &&
        occupied_endpoint(service.ready, budget) is Some(endpoint) {
        return Some(
          service_failure(
            self.graph,
            service.name,
            "preflight",
            "readiness endpoint \{endpoint} is already listening",
          ),
        )
      }
      if self.crashed("startup") is Some(failure) {
        return Some(failure)
      }
      let left = (deadline - @async.now()).to_int()
      if left <= 0 {
        return Some(
          startup_timeout(self.graph, self.events, active=service.name),
        )
      }
      let prefix = "\{self.directory}/service-\{service.name}"
      let port_file = "\{self.fixture_directory}/\{service.name}.port"
      record(self.events, "service_starting", service=service.name)
      let spawn_budget = left.min(
        self.service_spawn_timeouts_ms.get(service.name).unwrap_or(left),
      )
      let child = @async.with_timeout_opt(spawn_budget, () => {
        start_child(
          group,
          service.program,
          service.args,
          service.cwd,
          prefix,
          self.shutdown_deadline,
          self.log_limit,
          child => {
            self.children[i] = Some(child)
            record(
              self.events,
              "service_started",
              service=service.name,
              detail=child.process.pid.to_string(),
            )
          },
          self.resources,
          self.fixture_directory,
          self.run_id,
          port_file~,
          inherited=self.inherited,
          log_secrets=self.log_secrets,
          overrides=self.service_environment
            .get(service.name)
            .unwrap_or(Map([])),
          before_spawn=() => self.check_before_spawn("startup"),
        )
      }) catch {
        DependencyExited(failure) => return Some(failure)
        error =>
          return Some(
            service_failure(self.graph, service.name, "spawn", "\{error}"),
          )
      }
      guard child is Some(child) else {
        if spawn_budget == left {
          return Some(startup_timeout(self.graph, self.events))
        }
        return Some(
          service_failure(
            self.graph,
            service.name,
            "spawn",
            "startup deadline exceeded",
          ),
        )
      }

      self.watch_exit(group, child)
      self.probes[i] = Some(
        group.spawn(
          async fn() {
            defer ignore(self.changes.try_put(()))
            wait_ready(service.ready, self.run_id, port_file~, check?)
          },
          no_wait=true,
        ),
      )
    }
    if !schedule.complete() {
      let changed = @async.with_timeout_opt(remaining_ms(deadline), () => {
        self.changes.get()
      })
      guard changed is Some(_) else {
        if self.crashed("startup") is Some(failure) {
          return Some(failure)
        }
        return Some(startup_timeout(self.graph, self.events))
      }
    }
  }
  self.crashed("startup")
}

///|
async fn Session::execute(
  self : Session,
  group : @async.TaskGroup[Unit],
  argv : Array[String],
) -> Failure? {
  if self.startup(group) is Some(failure) {
    return Some(failure)
  }
  guard argv is [program, .. args] else { return None }
  record(self.events, "scenario_starting")
  let timeout = self.config.limits.scenario_timeout_ms
  let result = @async.with_timeout_opt(timeout, async fn() {
    let scenario = start_child(
      group,
      program,
      args.to_owned(),
      None,
      self.directory + "/scenario",
      self.shutdown_deadline,
      self.log_limit,
      child => self.scenario = Some(child),
      self.resources,
      self.fixture_directory,
      self.run_id,
      inherited=self.inherited,
      log_secrets=self.log_secrets,
      before_spawn=() => self.check_before_spawn("scenario"),
    )
    self.watch_exit(group, scenario)
    for ;; {
      if self.crashed("scenario") is Some(failure) {
        break Some(failure)
      }
      if scenario.process.try_wait() is Some(code) {
        self.scenario_exit = Some(code)
        record(self.events, "scenario_exited", detail=code.to_string())
        break if code == 0 {
          None
        } else {
          Some(
            session_failure(
              "scenario",
              "scenario exited unsuccessfully",
              exit_code=code,
            ),
          )
        }
      }
      self.changes.get()
    }
  }) catch {
    DependencyExited(failure) => return Some(failure)
    error => return Some(session_failure("scenario", "\{error}"))
  }
  match result {
    Some(failure) => failure
    None => Some(session_failure("scenario", "scenario deadline exceeded"))
  }
}

///|
async fn Session::reap(
  self : Session,
  child : Child,
  grace_deadline : Int64,
  hard_deadline : Int64,
  name? : String,
) -> Bool {
  record(self.events, "stopping", service?=name)
  self.record_stop(stop_child(child, grace_deadline, hard_deadline), name?)
}

///|
async fn stop_child(
  child : Child,
  grace_deadline : Int64,
  hard_deadline : Int64,
) -> Result[Int32?, String] {
  Ok(child.stop(grace_deadline, hard_deadline)) catch {
    error => Err("\{error}")
  }
}

///|
fn Session::record_stop(
  self : Session,
  result : Result[Int32?, String],
  name? : String,
) -> Bool {
  guard result is Ok(code) else {
    if result is Err(error) {
      record(self.events, "cleanup_failed", service?=name, detail=error)
    }
    return false
  }
  record(
    self.events,
    if code is Some(_) {
      "stopped"
    } else {
      "cleanup_failed"
    },
    service?=name,
    detail?=code.map(fn(value) { value.to_string() }),
  )
  code is Some(_)
}

///|
async fn Session::cleanup(self : Session, failure : Failure?) -> Failure? {
  for probe in self.probes {
    if probe is Some(task) {
      task.cancel()
    }
  }
  if failure is Some(cause) {
    record(
      self.events,
      "session_failed",
      service?=cause.service,
      detail=cause.phase,
    )
    for name in cause.affected {
      let index = self.config.services
        .iter()
        .find_first(fn(service) { service.name == name })
      if index is Some(service) {
        let started = self.events
          .iter()
          .any(fn(event) {
            event.event == "service_started" &&
            event.service == Some(service.name)
          })
        record(
          self.events,
          if started {
            "service_affected"
          } else {
            "service_blocked"
          },
          service=name,
          detail?=cause.service
            .bind(root => self.graph.dependency_path(root, name))
            .map(path => path.join(" -> ")),
        )
      }
    }
  }
  let mut ok = true
  let ordered : Array[(Child, String?)] = []
  let by_name : Map[String, Int32] = Map([])
  for i, service in self.config.services {
    by_name[service.name] = i
  }
  let grace_deadline = @async.now() +
    self.config.limits.shutdown_grace_ms.to_int64()
  let hard_deadline = grace_deadline + 2000L
  self.shutdown_deadline.val = Some(grace_deadline)
  if self.scenario is Some(child) {
    ordered.push((child, None))
    if !self.reap(child, grace_deadline, hard_deadline) {
      ok = false
    }
  }
  for tier in self.graph.layers().rev() {
    let children = tier
      .rev()
      .filter_map(name => {
        self.children[by_name[name]].map(child => (child, name))
      })
    let stops : Array[async () -> Result[Int32?, String]] = []
    for (child, name) in children {
      ordered.push((child, Some(name)))
      record(self.events, "stopping", service=name)
      stops.push(() => stop_child(child, grace_deadline, hard_deadline))
    }
    let results = @async.all(
      stops[:],
      max_concurrent=self.config.limits.max_parallel,
    )
    for i, result in results {
      if !self.record_stop(result, name=children[i].1) {
        ok = false
      }
    }
  }
  let log_deadline = @async.now() + 500L
  for (child, name) in ordered {
    let logs = child.log_status(log_deadline)
    record(self.events, "log_capture", service?=name, detail=logs)
    if logs != "complete" && logs != "truncated" {
      ok = false
    }
  }
  if !ok && failure is None {
    Some(
      session_failure(
        "cleanup", "one or more processes or log streams did not close cleanly",
      ),
    )
  } else {
    failure
  }
}

///|
/// Run a trusted configuration and write a versioned report into a fresh directory.
/// On Linux, set reap_orphans only in a dedicated process: it enables process-wide
/// adoption of orphaned descendants. MoonHarness reaps only its managed groups.
pub async fn run(
  config : @harness.Config,
  command : Array[String],
  output_root~ : String = ".moonharness",
  reap_orphans~ : Bool = false,
  env_allowlist? : Array[String],
  service_environment~ : Map[String, Map[String, String]] = Map([]),
  redact_logs~ : Array[String] = [],
  readiness_checks~ : Map[String, ReadinessCheck] = Map([]),
  service_spawn_timeouts_ms~ : Map[String, Int32] = Map([]),
) -> (RunReport, String) {
  let config = {
    ..config,
    services: config.services.map(fn(service) {
      {
        ..service,
        args: service.args.copy(),
        depends_on: service.depends_on.copy(),
      }
    }),
  }
  let command = command.copy()
  for index, argument in command {
    guard !argument.contains("\u0000") && (index != 0 || !argument.is_empty()) else {
      fail("invalid scenario command argument at index \{index}")
    }
  }
  let graph = config.validate()
  let inherited = env_allowlist.map(names => inherited_environment(names))
  let service_environment = checked_environment(graph, service_environment)
  let log_secrets = prepare_redaction(redact_logs)
  let readiness_checks = readiness_checks.copy()
  for name in readiness_checks.keys() {
    guard graph.dependencies(name) is Some(_) else {
      fail("readiness check for unknown service '\{name}'")
    }
  }
  let service_spawn_timeouts_ms = service_spawn_timeouts_ms.copy()
  for name, timeout in service_spawn_timeouts_ms {
    guard graph.dependencies(name) is Some(_) &&
      timeout >= 1 &&
      timeout <= 600000 else {
      fail("invalid spawn deadline for service '\{name}'")
    }
  }
  if reap_orphans {
    enable_orphan_reaping()
  }
  let count = config.services.length()
  guard @env.rand(12) is Some(entropy) else {
    fail("cannot allocate a unique run directory")
  }
  let unique = entropy
    .to_array()
    .map(fn(byte) { byte.to_int().to_string() })
    .join("-")
  let run_id = "\{@env.now()}-\{unique}"
  @fs.mkdir(output_root, recursive=true, permission=0o700) catch {
    error => {
      let existing = Some(@fs.kind(output_root, follow_symlink=false)) catch {
        _ => None
      }
      guard existing is Some(Directory) else { raise error }
    }
  }
  guard @fs.kind(output_root, follow_symlink=false) is Directory else {
    fail("run output root must be a directory")
  }
  let directory = "\{@fs.realpath(output_root)}/\{run_id}"
  @fs.mkdir(directory, permission=0o700)
  let fixture_directory = directory + "/fixture"
  @fs.mkdir(fixture_directory, permission=0o700)
  let session : Session = {
    graph,
    config,
    directory,
    fixture_directory,
    run_id,
    shutdown_deadline: Ref(None),
    log_limit: stream_log_limit(
      count + (if command.is_empty() { 0 } else { 1 }),
    ),
    events: [],
    children: Array::make(count, None),
    resources: [],
    probes: Array::make(count, None),
    changes: @async.Queue(kind=DiscardOldest(1)),
    inherited,
    service_environment,
    log_secrets,
    readiness_checks,
    service_spawn_timeouts_ms,
    scenario: None,
    scenario_exit: None,
  }
  // Close captured handles after every child task has finished. In particular,
  // registering a handle must be safe even while the group is being cancelled.
  defer (for close in session.resources.rev() {
    close()
  })
  let mut failure : Failure? = None
  record(session.events, "session_started")
  let completed = @async.handle_cancellation(() => {
    @async.with_task_group(async fn(group) {
      let result = @async.handle_cancellation(() => {
        session.execute(group, command)
      }) catch {
        error => Some(Some(session_failure("runtime", "\{error}")))
      }
      let cause = result.unwrap_or(
        Some(session_failure("cancelled", "session interrupted")),
      )
      failure = @async.protect_from_cancel(() => session.cleanup(cause))
    })
  })
  if completed is None && failure is None {
    failure = Some(session_failure("cancelled", "session interrupted"))
  }
  let cleaned = @async.protect_from_cancel(async fn() {
    guard @fs.kind(fixture_directory, follow_symlink=false) is Directory else {
      fail("refusing to traverse a replaced fixture directory")
    }
    @fs.rmdir(fixture_directory, recursive=true)
    true
  }) catch {
    error => {
      record(session.events, "fixture_cleanup_failed", detail="\{error}")
      false
    }
  }
  if cleaned {
    record(session.events, "fixture_removed")
  } else if failure is None {
    failure = Some(
      session_failure("cleanup", "fixture directory could not be removed"),
    )
  }
  record(session.events, "session_finished")
  let report : RunReport = {
    version: 1,
    run_id,
    success: failure is None,
    failure,
    events: session.events,
    scenario_exit_code: session.scenario_exit,
  }
  let report_path = @async.protect_from_cancel(() => session.publish(report))
  (report, report_path)
}
