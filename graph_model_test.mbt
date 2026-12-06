///|
fn model_service(
  index : Int32,
  dependencies : Array[String],
) -> @moonharness.Service {
  {
    name: "node-\{index}",
    program: "fixture",
    args: [],
    cwd: None,
    depends_on: dependencies,
    ready: Alive,
  }
}

///|
fn check_model(
  services : Array[@moonharness.Service],
  parallel : Int32,
) -> Unit raise {
  let graph = @moonharness.Graph::build(services)
  let order = graph.startup_order()
  assert_eq(order.length(), services.length())
  assert_eq(graph.shutdown_order(), order.rev())
  let positions : Map[String, Int32] = Map([])
  for i, name in order {
    assert_false(positions.contains(name))
    positions[name] = i
  }
  for service in services {
    for dependency in service.depends_on {
      assert_true(positions[dependency] < positions[service.name])
    }
  }
  let schedule = graph.schedule(parallel)
  let finished : Map[String, Unit] = Map([])
  let launched : Map[String, Unit] = Map([])
  while !schedule.complete() {
    let batch = schedule.dispatch()
    assert_true(!batch.is_empty() && batch.length() <= parallel)
    assert_true(schedule.dispatch().is_empty())
    for index in batch {
      let service = services[index]
      assert_false(launched.contains(service.name))
      launched[service.name] = ()
      for dependency in service.depends_on {
        assert_true(finished.contains(dependency))
      }
    }
    for index in batch.rev() {
      schedule.ready(index)
      finished[services[index].name] = ()
    }
  }
  assert_eq(finished.length(), services.length())
}

///|
test "seeded DAGs preserve dependency and capacity invariants" {
  let mut seed = 195873U
  for round in 0..<1000 {
    let count = 2 + round % 23
    let nodes = []
    for i in 0..<count {
      let dependencies = []
      for parent in 0..<i {
        seed = seed * 1664525U + 1013904223U
        if (seed >> 24) % 5U == 0U {
          dependencies.push("node-\{parent}")
        }
      }
      nodes.push(model_service(i, dependencies))
    }
    check_model(nodes.rev(), 1 + round % 8)
  }
}

///|
test "cycles are rejected across 200 reproducible graphs" {
  for round in 0..<200 {
    let count = 2 + round % 31
    let cycle = Array::makei(count, i => {
      let next = (i + 1) % count
      model_service(i, ["node-\{next}"])
    })
    let rejected = try {
      ignore(@moonharness.Graph::build(cycle))
      false
    } catch {
      error => error.to_string().contains("dependency cycle")
    }
    assert_true(rejected)
  }
}

///|
test "256-node chains, stars and independent branches schedule correctly" {
  check_model(
    Array::makei(256, i => {
      model_service(i, if i == 0 { [] } else { ["node-\{i - 1}"] })
    }),
    4,
  )
  check_model(
    Array::makei(256, i => {
      model_service(i, if i == 0 { [] } else { ["node-0"] })
    }),
    16,
  )
  check_model(Array::makei(256, i => model_service(i, [])), 64)
}
