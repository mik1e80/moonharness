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
