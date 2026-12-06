///|
test "typed configurations share validation with the JSON entry point" {
  let config = @moonharness.parse_config(
    "{\"version\":1,\"services\":[{\"name\":\"db\",\"program\":\"db\"}]}",
  )
  let bad = { ..config, limits: { ..config.limits, max_parallel: 0, }, }
  let error = try {
    ignore(bad.validate())
    ""
  } catch {
    error => error.to_string()
  }
  assert_true(error.contains("$.limits.max_parallel"))
  assert_eq(config.validate().startup_order(), ["db"])
}

///|
test "services cannot share a fixed readiness endpoint" {
  let config = @moonharness.parse_config(
    "{\"version\":1,\"services\":[{\"name\":\"db\",\"program\":\"db\"}]}",
  )
  let ready : @moonharness.Probe = Tcp("127.0.0.1", 18081, 100)
  let first = { ..config.services[0], ready, }
  let second = { ..first, name: "api", }
  let shared = { ..config, services: [first, second], }
  let error = try {
    ignore(shared.validate())
    ""
  } catch {
    error => error.to_string()
  }
  assert_true(error.contains("$.services[1].ready.port"))
}

///|
test "invalid service names and paths are rejected across generated inputs" {
  let prefix = "{\"version\":1,\"services\":[{\"program\":\"fixture\",\"name\":"
  for i in 0..<16 {
    for bad in ["../escape-\{i}", "name/\{i}", "BAD-\{i}", "name\\\{i}"] {
      let input = prefix + Json(bad).stringify() + "}]}"
      let rejected = try {
        ignore(@moonharness.parse_config(input))
        false
      } catch {
        error => error.to_string().contains("$.services[0].name")
      }
      assert_true(rejected)
    }
  }
}

///|
test "dynamic readiness requires an HTTP run identity" {
  let prefix =
    #|{"version":1,"services":[{"name":"api","program":"api","ready":
  let config = @moonharness.parse_config(
    prefix + "{\"kind\":\"http\",\"port\":0,\"verify_run_id\":true}}]}",
  )
  assert_true(config.services[0].ready is HttpSession(_, 0, _, _, _))
  for kind in ["tcp", "http"] {
    let error = try {
      ignore(
        @moonharness.parse_config(
          prefix + "{\"kind\":\"\{kind}\",\"port\":0}}]}",
        ),
      )
      ""
    } catch {
      error => error.to_string()
    }
    assert_true(error.contains("$.services[0].ready.port"))
  }
}
