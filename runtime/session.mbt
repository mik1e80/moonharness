///|
priv struct Session {
  graph : @harness.Graph
  config : @harness.Config
  directory : String
  fixture_directory : String
  events : Array[Event]
  children : Array[Child?]
  resources : Array[() -> Unit]
  probes : Array[@async.Task[(Bool, Int64)]?]
  traces : Array[Trace]
  mut scenario : Child?
  mut scenario_exit : Int32?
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
fn within_startup_budget(completed : Int64, deadline : Int64) -> Bool {
  completed <= deadline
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
      if task is Some(task) && task.try_wait() is Some((ready, completed)) {
        if !within_startup_budget(completed, deadline) {
          continue
        }
        let name = self.config.services[i].name
        if !ready {
          return Some({
            ..service_failure(
              self.graph,
              name,
              "readiness",
              "readiness deadline exceeded",
            ),
            probe: Some(Json::object(self.traces[i].fields)),
          })
        }
        self.probes[i] = None
        schedule.ready(i)
        record(self.events, "service_ready", service=name)
      }
    }
    if schedule.complete() {
      break
    }
    let remaining = deadline - @async.now()
    if remaining <= 0 {
      return Some(startup_timeout(self.graph, self.events))
    }
    for i in schedule.dispatch() {
      let service = self.config.services[i]
      let left = (deadline - @async.now()).to_int()
      if left <= 0 {
        return Some(startup_timeout(self.graph, self.events))
      }
      let prefix = "\{self.directory}/service-\{service.name}"
      record(self.events, "service_starting", service=service.name)
      let child = @async.with_timeout_opt(left, () => {
        start_child(
          group,
          service.program,
          service.args,
          service.cwd,
          prefix,
          self.config.limits.shutdown_grace_ms,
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
          self.environment(Some(service)),
        )
      }) catch {
        error =>
          return Some(
            service_failure(self.graph, service.name, "spawn", "\{error}"),
          )
      }
      guard child is Some(_) else {
        return Some(startup_timeout(self.graph, self.events))
      }

      self.probes[i] = Some(
        group.spawn(
          async fn() {
            let ready = wait_ready(
              service.ready,
              trace=self.traces[i],
              file=self.port_file(service.name),
            )
            (ready, @async.now())
          },
          no_wait=true,
        ),
      )
    }
    if !schedule.complete() {
      let left = deadline - @async.now()
      if left > 0 {
        @async.sleep(left.min(10L).to_int())
      } else {
        @async.pause()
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
      self.config.limits.shutdown_grace_ms,
      child => self.scenario = Some(child),
      self.resources,
      self.environment(None),
    )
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
      @async.sleep(10)
    }
  }) catch {
    error => return Some(session_failure("scenario", "\{error}"))
  }
  match result {
    Some(failure) => failure
    None => Some(session_failure("scenario", "scenario deadline exceeded"))
  }
}

///|
async fn Session::reap(self : Session, child : Child, name? : String) -> Bool {
  record(self.events, "stopping", service?=name)
  let code = child.stop(self.config.limits.shutdown_grace_ms) catch {
    error => {
      record(self.events, "cleanup_failed", service?=name, detail="\{error}")
      return false
    }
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
  let logs = child.log_status()
  record(self.events, "log_capture", service?=name, detail=logs)
  code is Some(_) && (logs == "complete" || logs == "truncated")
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
        )
      }
    }
  }
  let mut ok = true
  if self.scenario is Some(child) && !self.reap(child) {
    ok = false
  }
  let by_name : Map[String, Int32] = Map([])
  for i, service in self.config.services {
    by_name[service.name] = i
  }
  for name in self.graph.shutdown_order() {
    if self.children[by_name[name]] is Some(child) && !self.reap(child, name~) {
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
  let parent = pin_dir(directory)
  defer unpin_dir(parent)
  let fixture_directory = directory + "/fixture"
  @fs.mkdir(fixture_directory, permission=0o700)
  let fixture = pin_dir(fixture_directory)
  let mut pinned = true
  defer (if pinned { unpin_dir(fixture) })
  let session : Session = {
    graph,
    config,
    directory,
    fixture_directory,
    events: [],
    children: Array::make(count, None),
    resources: [],
    probes: Array::make(count, None),
    traces: Array::makei(count, _ => new_trace()),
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
    clear_fixture(parent, fixture, fixture_directory)
    unpin_dir(fixture)
    pinned = false
    if @async.platform is Windows {
      @fs.rmdir(fixture_directory)
    }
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
    scenario: session.scenario_result(failure, !command.is_empty()),
  }
  let report_path = @async.protect_from_cancel(() => session.publish(report))
  (report, report_path)
}

///|
fn Session::scenario_result(
  self : Session,
  failure : Failure?,
  requested : Bool,
) -> Json {
  let fields : Map[String, Json] = {
    "exit_code": match self.scenario_exit {
      Some(code) => Json(code)
      None => Json::null()
    },
  }
  let status = if !requested {
    "not_requested"
  } else if self.scenario_exit is Some(code) {
    if code == 0 {
      "passed"
    } else {
      "failed"
    }
  } else if !self.events.any(e => e.event == "scenario_starting") {
    "not_started"
  } else if failure is Some(cause) {
    if cause.phase == "cancelled" {
      fields["reason"] = "interrupted"
      "cancelled"
    } else if cause.service is Some(name) {
      fields["reason"] = "dependency_crashed"
      fields["service"] = Json(name)
      "cancelled"
    } else if cause.message == "scenario deadline exceeded" {
      "timed_out"
    } else {
      fields["reason"] = Json(cause.message)
      if self.scenario is None {
        "spawn_failed"
      } else {
        "failed"
      }
    }
  } else {
    "unknown"
  }
  fields["status"] = Json(status)
  if self.scenario is Some(child) {
    fields["stdout_log"] = "scenario.stdout.log"
    fields["stderr_log"] = "scenario.stderr.log"
    fields["logs"] = child.logs()
    for e in self.events {
      if e.event == "stopped" && e.service is None && e.detail is Some(code) {
        fields["stop_exit_code"] = Json(
          @string.parse_int(code) catch {
            _ => return Json::object(fields)
          },
        )
      }
    }
  }
  Json::object(fields)
}
