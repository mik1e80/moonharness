///|
fn environment_names(list : String) -> Array[String] {
  if list.is_empty() {
    []
  } else {
    list.split(",").map(name => name.to_owned()).collect()
  }
}

///|
fn run_options(
  args : ArrayView[String],
  allowlist : Array[String]?,
  secrets : Array[String],
) -> (Array[String], Array[String]?, Array[String]) raise {
  match args {
    [] => ([], allowlist, secrets)
    ["--", program, .. rest] => ([program, ..rest], allowlist, secrets)
    ["--inherit-env", names, .. rest] if allowlist is None =>
      run_options(rest, Some(environment_names(names)), secrets)
    ["--redact-env", names, .. rest] => {
      for name in environment_names(names) {
        if @env.get_env_var(name) is Some(value) {
          secrets.push(value)
        }
      }
      run_options(rest, allowlist, secrets)
    }
    _ => fail(Usage)
  }
}
