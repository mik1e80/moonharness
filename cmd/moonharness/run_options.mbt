///|
priv enum ScenarioInput {
  Single(Array[String])
  Batch(String)
}

///|
priv struct RunOptions {
  scenario : ScenarioInput
  allowlist : Array[String]?
  secrets : Array[String]
}

///|
fn environment_names(list : String) -> Array[String] raise {
  let names = if list.is_empty() {
    []
  } else {
    list.split(",").map(name => name.to_owned()).collect()
  }
  guard names.all(name => {
    !name.is_empty() && !name.contains("=") && !name.contains("\u0000")
  }) else {
    fail("invalid environment variable name")
  }
  names
}

///|
fn run_options(
  args : ArrayView[String],
  scenario~ : ScenarioInput = Single([]),
  allowlist? : Array[String],
  secrets~ : Array[String] = [],
) -> RunOptions raise {
  match args {
    [] => { scenario, allowlist, secrets, }
    ["--", program, .. rest] if scenario is Single(_) =>
      { scenario: Single([program, ..rest]), allowlist, secrets, }
    ["--scenarios", file, .. rest] if scenario is Single(_) && !file.is_empty() =>
      run_options(rest, scenario=Batch(file), allowlist?, secrets~)
    ["--inherit-env", names, .. rest] if allowlist is None =>
      run_options(rest, scenario~, allowlist=environment_names(names), secrets~)
    ["--redact-env", names, .. rest] => {
      for name in environment_names(names) {
        if @env.get_env_var(name) is Some(value) {
          secrets.push(value)
        }
      }
      run_options(rest, scenario~, allowlist?, secrets~)
    }
    _ => fail(Usage)
  }
}
