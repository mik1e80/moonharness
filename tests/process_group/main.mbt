///|
const Cli = "_build/native/debug/build/cmd/moonharness/moonharness.exe"

///|
const Leaf = "trap '' TERM; printf '%s\\n' \"$$\" > leaf.pid; exec /bin/sleep 12"

///|
const Branch = "trap '' TERM; printf '%s\\n' \"$$\" > branch.pid; /bin/sh -c \"$1\" leaf & wait"

///|
const Tree = "/bin/sh -c \"$1\" branch \"$2\" & if [ \"$3\" = crash ]; then while [ ! -s leaf.pid ] || [ ! -f scenario.started ]; do /bin/sleep 0.01; done; exit 23; fi; wait"

///|
async fn marker(path : String) -> String {
  for ;; {
    let value = Some(@fs.read_file(path).text().trim().to_owned()) catch {
      _ => None
    }
    if value is Some(pid) && pid != "" {
      break pid
    }
    @async.sleep(10)
  }
}

///|
async fn assert_missing(pid : String) -> Unit {
  @async.with_timeout(3000, async fn() {
    for ;; {
      let gone = if @async.platform is MacOS {
        @process.run("/bin/kill", ["-0", pid]) != 0
      } else {
        !@fs.exists("/proc/\{pid}")
      }
      if gone {
        break
      }
      @async.sleep(10)
    }
  }) catch {
    _ => fail("descendant PID \{pid} is still present")
  }
}

///|
fn create_config(kind : String) -> Json {
  let services : Array[Json] = if kind == "scenario" {
    [{ "name": "service", "program": "/bin/sleep", "args": ["12"] }]
  } else {
    let behavior = if kind == "crash" { "crash" } else { "wait" }
    let args = [Tree, "tree", Branch, Leaf, behavior]
    let command = ["-c", ..args]
    let service : Map[String, Json] = {
      "name": Json("service"),
      "program": Json("/bin/sh"),
      "args": Json(command),
    }
    if kind == "readiness" {
      service["ready"] = { "kind": "http", "port": 1, "timeout_ms": 800 }
    }
    [Json::object(service)]
  }
  {
    "version": 1,
    "limits": {
      "max_parallel": 1,
      "shutdown_grace_ms": 100,
      "scenario_timeout_ms": 1800,
    },
    "services": Json(services),
  }
}

///|
async fn read_report(case_dir : String) -> Json {
  let root = case_dir + "/.moonharness"
  guard @fs.readdir(root) is [name] else { fail("expected one run directory") }
  @json.parse(@fs.read_file("\{root}/\{name}/report.json").text())
}

///|
async fn check_case(
  cli : String,
  root : String,
  kind : String,
  phase : String,
  signal? : String,
) -> Unit {
  let case_dir = "\{root}/\{kind}"
  @fs.mkdir(case_dir)
  @fs.write_file(case_dir + "/config.json", create_config(kind).stringify())
  let args = ["run", "--config", "config.json"]
  if kind == "scenario" {
    args.append(["--", "/bin/sh", "-c", Tree, "tree", Branch, Leaf, "wait"])
  } else if kind == "crash" {
    args.append([
      "--", "/bin/sh", "-c", ": > scenario.started; exec /bin/sleep 12",
    ])
  } else if kind != "readiness" {
    args.append(["--", "/bin/sleep", "12"])
  }
  let (status, branch, leaf) = @async.with_task_group(async fn(group) {
    let process = @process.spawn(group, cli, args, cwd=case_dir)
    let branch = @async.with_timeout(5000, () => {
      marker(case_dir + "/branch.pid")
    })
    let leaf = @async.with_timeout(5000, () => marker(case_dir + "/leaf.pid"))
    if signal is Some(signal) {
      assert_eq(@process.run("/bin/kill", [signal, process.pid.to_string()]), 0)
    }
    let status = @async.with_timeout(7000, () => process.wait())
    (status, branch, leaf)
  })
  assert_missing(leaf)
  assert_missing(branch)
  let report = read_report(case_dir)
  guard report
    is {
      "success": false,
      "failure": { "phase": String(actual), .. },
      "events": Array(events),
      ..
    } else {
    fail("missing failure diagnostics: \{report.stringify()}")
  }
  assert_eq(actual, phase)
  assert_eq(status, 1)
  if events.any(event => event is { "event": "cleanup_failed", .. }) {
    fail(report.stringify())
  }
  if kind == "crash" {
    guard report is { "failure": { "exit_code": Number(23, ..), .. }, .. } else {
      fail("service leader's crash code was lost")
    }
  }
  println("PASS \{kind}: leader exited and both descendants were removed")
}

///|
async fn main {
  let cli = @fs.realpath(Cli)
  let root = "\{@fs.realpath(".")}/.moonharness/process-group-\{@env.now()}"
  @fs.mkdir(root, recursive=true)
  @async.with_timeout(45000, async fn() {
    check_case(cli, root, "readiness", "readiness")
    check_case(cli, root, "scenario", "scenario")
    check_case(cli, root, "crash", "scenario")
    check_case(cli, root, "interrupt", "cancelled", signal="-INT")
    check_case(cli, root, "terminate", "cancelled", signal="-TERM")
  })
}
