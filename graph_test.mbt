///|
test "automatic ports do not collide and literal JSON zero remains invalid" {
  let input =
    #|{"version":1,"services":[{"name":"a","program":"x","ready":{"kind":"tcp","port":"auto"}},{"name":"b","program":"x","ready":{"kind":"http","port":"auto"}}]}
  let config = @moonharness.parse_config(input)
  ignore(config.validate())
  assert_true(config.services[0].ready is Tcp(_, 0, _))
  let rejected = try {
    ignore(@moonharness.parse_config(input.replace(old="\"auto\"", new="0")))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
test "dependency layers, teardown order and transitive impact" {
  let config = @moonharness.parse_config(
    (
      #|{"version":1,"services":[{"name":"api","program":"demo","depends_on":["auth","db"]},{"name":"auth","program":"demo"},{"name":"db","program":"demo"},{"name":"gateway","program":"demo","depends_on":["api"]}]}
    ),
  )
  let graph = @moonharness.Graph::build(config.services)
  assert_eq(graph.layers(), [["auth", "db"], ["api"], ["gateway"]])
  assert_eq(graph.shutdown_order(), ["gateway", "api", "db", "auth"])
  assert_eq(graph.affected("db").unwrap(), ["api", "gateway"])
}

///|
test "dependency cycle includes the cycle path" {
  let config = @moonharness.parse_config(
    (
      #|{"version":1,"services":[{"name":"a","program":"demo","depends_on":["b"]},{"name":"b","program":"demo","depends_on":["a"]}]}
    ),
  )
  let result = Ok(@moonharness.Graph::build(config.services)) catch {
    e => Err(e)
  }
  guard result is Err(error) else { fail("expected a dependency cycle") }
  assert_true(error.to_string().contains("a -> b -> a"))
}

///|
test "unknown fields produce a path without executing a program" {
  let result = Ok(
    @moonharness.parse_config(
      (
        #|{"version":1,"services":[{"name":"a","program":"unused","readiness":{}}]}
      ),
    ),
  ) catch {
    e => Err(e)
  }
  guard result is Err(error) else { fail("expected an unknown field") }
  assert_true(error.to_string().contains("$.services[0].readiness"))
}

///|
test "ready dependencies advance while an independent service is still starting" {
  let input =
    #|{"version":1,"services":[{"name":"a","program":"demo"},{"name":"b","program":"demo"},{"name":"c","program":"demo","depends_on":["a"]}]}
  let config = @moonharness.parse_config(input)
  let schedule = @moonharness.Graph::build(config.services).schedule(2)
  assert_eq(schedule.dispatch(), [0, 1])
  assert_eq(schedule.dispatch(), [])
  schedule.ready(0)
  assert_eq(schedule.dispatch(), [2])
  assert_false(schedule.complete())
  schedule.ready(2)
  schedule.ready(1)
  assert_true(schedule.complete())
}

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
  let second = {
    ..first,
    name: "api",
    ready: Http("127.0.0.1", 18081, "/health", 200, 100),
  }
  let shared = { ..config, services: [first, second], }
  let error = try {
    ignore(shared.validate())
    ""
  } catch {
    error => error.to_string()
  }
  assert_true(error.contains("$.services[1].ready.port"))
  let ipv6 = { ..second, ready: Http("::1", 18081, "/health", 200, 100), }
  let distinct = { ..config, services: [first, ipv6], }
  ignore(distinct.validate())
}

///|
test "duplicate keys are rejected after decoding at every depth" {
  for
    input in [
      (
        #|{"version":1,"version":1,"services":[{"name":"a","program":"x"}]}
      ),
      (
        #|{"version":1,"services":[{"name":"a","\u006eame":"b","program":"x"}]}
      ),
      (
        #|{"version":1,"limits":{"max_parallel":1,"max_parallel":2},"services":[{"name":"a","program":"x"}]}
      ),
    ] {
    let result = Ok(@moonharness.parse_config(input)) catch { e => Err(e) }
    guard result is Err(error) else { fail("accepted duplicate key") }
    assert_true(error.to_string().contains("Duplicate key"))
  }
}
