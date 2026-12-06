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
  assert_eq(
    graph.dependency_path("db", "gateway"),
    Some(["db", "api", "gateway"]),
  )
  assert_eq(graph.dependency_path("gateway", "db"), None)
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
