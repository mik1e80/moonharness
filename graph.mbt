///|
/// Stable dependency order with indexed incoming and outgoing edges.
pub struct Graph {
  nodes : Array[String]
  indexes : Map[String, Int32]
  incoming : Array[Array[Int32]]
  outgoing : Array[Array[Int32]]
  sorted : Array[Int32]
  tiers : Array[Array[Int32]]
}

///|
fn find_cycle(
  incoming : Array[Array[Int32]],
  remaining : Array[Int32],
  nodes : Array[String],
) -> String {
  let seen : Map[Int32, Int32] = Map([])
  let chain : Array[Int32] = []
  let mut node = 0
  while remaining[node] == 0 {
    node += 1
  }
  while !seen.contains(node) {
    seen[node] = chain.length()
    chain.push(node)
    node = incoming[node]
      .iter()
      .find_first(fn(parent) { remaining[parent] > 0 })
      .unwrap()
  }
  let path : Array[String] = []
  for i in seen[node]..<chain.length() {
    path.push(nodes[chain[i]])
  }
  path.push(nodes[node])
  path.join(" -> ")
}

///|
/// Build a graph using declaration order to break ties within each layer.
pub fn Graph::build(services : Array[Service]) -> Graph raise ConfigError {
  let nodes = services.map(fn(service) { service.name })
  let indexes : Map[String, Int32] = Map([])
  let incoming = Array::makei(nodes.length(), fn(_) { [] })
  let outgoing = Array::makei(nodes.length(), fn(_) { [] })
  for i, name in nodes {
    guard valid_service_name(name) else {
      raise invalid("$.services[\{i}].name", "invalid service name")
    }
    if indexes.contains(name) {
      raise invalid("$.services[\{i}].name", "duplicate service '\{name}'")
    }
    indexes[name] = i
  }
  for i, service in services {
    for j, dependency in service.depends_on {
      let path = "$.services[\{i}].depends_on[\{j}]"
      guard indexes.get(dependency) is Some(parent) else {
        raise invalid(path, "unknown service '\{dependency}'")
      }
      guard i != parent else {
        raise invalid(path, "service depends on itself")
      }
      guard !incoming[i].contains(parent) else {
        raise invalid(path, "duplicate dependency '\{dependency}'")
      }
      incoming[i].push(parent)
      outgoing[parent].push(i)
    }
  }
  let remaining = incoming.map(fn(parents) { parents.length() })
  let sorted : Array[Int32] = []
  let tiers : Array[Array[Int32]] = []
  let mut frontier : Array[Int32] = []
  for i, count in remaining {
    if count == 0 {
      frontier.push(i)
    }
  }
  while !frontier.is_empty() {
    tiers.push(frontier)
    let next : Array[Int32] = []
    for node in frontier {
      sorted.push(node)
      for child in outgoing[node] {
        remaining[child] -= 1
        if remaining[child] == 0 {
          next.push(child)
        }
      }
    }
    next.sort()
    frontier = next
  }
  guard sorted.length() == nodes.length() else {
    raise invalid(
      "$.services",
      "dependency cycle: \{find_cycle(incoming, remaining, nodes)}",
    )
  }
  { nodes, indexes, incoming, outgoing, sorted, tiers, }
}

///|
pub fn Graph::layers(self : Graph) -> Array[Array[String]] {
  self.tiers.map(fn(tier) { tier.map(fn(i) { self.nodes[i] }) })
}

///|
pub fn Graph::startup_order(self : Graph) -> Array[String] {
  self.sorted.map(fn(i) { self.nodes[i] })
}

///|
pub fn Graph::shutdown_order(self : Graph) -> Array[String] {
  self.startup_order().rev()
}

///|
pub fn Graph::dependencies(self : Graph, name : String) -> Array[String]? {
  self.indexes
  .get(name)
  .map(fn(node) { self.incoming[node].map(fn(i) { self.nodes[i] }) })
}

///|
/// Return transitive dependents in stable topological order.
pub fn Graph::affected(self : Graph, name : String) -> Array[String]? {
  guard self.indexes.get(name) is Some(node) else { return None }
  let reachable = Array::make(self.nodes.length(), false)
  for child in self.outgoing[node] {
    reachable[child] = true
  }
  let result : Array[String] = []
  for i in self.sorted {
    if reachable[i] {
      result.push(self.nodes[i])
      for child in self.outgoing[i] {
        reachable[child] = true
      }
    }
  }
  Some(result)
}
