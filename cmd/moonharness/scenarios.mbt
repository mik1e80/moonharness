///|
fn parse_scenarios(document : Json) -> Array[Array[String]] raise {
  guard document is Array(scenarios) &&
    !scenarios.is_empty() &&
    scenarios.length() <= 64 else {
    fail("expected an array of 1 to 64 scenario commands")
  }
  scenarios.mapi(fn(index, scenario) raise {
    guard scenario is Array(args) &&
      args is [String(program), ..] &&
      !program.is_empty() &&
      args.length() <= 257 else {
      fail("invalid scenario command at index \{index}")
    }
    args.map(fn(arg) raise {
      guard arg is String(value) && !value.contains("\u0000") else {
        fail("invalid argument in scenario \{index}")
      }
      value
    })
  })
}

///|
async fn read_scenarios(path : String) -> Array[Array[String]] {
  guard @fs.kind(path) is Regular else {
    fail("scenario list must be a regular local file")
  }
  let file = @fs.open(path, mode=ReadOnly)
  defer file.close()
  let size = file.size()
  guard file.kind() is Regular && size <= 1_048_576L else {
    fail("scenario list must be a regular file no larger than 1 MiB")
  }
  parse_scenarios(
    @json.parse(@utf8.decode(file.read_exactly_at(size.to_int(), position=0L))),
  )
}

///|
async fn run_scenarios(
  config : @harness.Config,
  commands : Array[Array[String]],
  env_allowlist~ : Array[String]?,
  redact_logs~ : Array[String],
) -> Int32 {
  let mut successful = true
  for command in commands {
    let (report, path) = @runtime.run(
      config,
      command,
      reap_orphans=true,
      env_allowlist?,
      redact_logs~,
    )
    println(path)
    if !report.success {
      successful = false
    }
    if report.failure is Some(failure) && failure.phase == "cancelled" {
      break
    }
  }
  if successful {
    0
  } else {
    1
  }
}
