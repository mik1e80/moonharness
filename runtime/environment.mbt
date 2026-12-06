///|
fn check_environment_key(key : String) -> Unit raise {
  guard !key.is_empty() && !key.contains("=") && !key.contains("\u0000") else {
    fail("invalid environment variable name")
  }
}

///|
fn inherited_environment(names : Array[String]) -> Map[String, String] raise {
  let selected = Map([])
  for key in names {
    check_environment_key(key)
    guard !key.to_upper().has_prefix("MOONHARNESS_") else {
      fail("MoonHarness environment variables are reserved")
    }
    if @env.get_env_var(key) is Some(value) {
      selected[key] = value
    }
  }
  selected
}

///|
fn checked_environment(
  graph : @harness.Graph,
  supplied : Map[String, Map[String, String]],
) -> Map[String, Map[String, String]] raise {
  let result = Map([])
  for service, values in supplied {
    guard graph.dependencies(service) is Some(_) else {
      fail("environment overrides for unknown service '\{service}'")
    }
    for key, value in values {
      check_environment_key(key)
      guard !key.to_upper().has_prefix("MOONHARNESS_") &&
        !value.contains("\u0000") else {
        fail("invalid environment override for service '\{service}'")
      }
    }
    result[service] = values.copy()
  }
  result
}
