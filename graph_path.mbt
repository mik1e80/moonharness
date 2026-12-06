///|
/// Return a shortest dependency path from a service to a downstream service.
pub fn Graph::dependency_path(
  self : Graph,
  source : String,
  target : String,
) -> Array[String]? {
  guard self.indexes.get(source) is Some(first) &&
    self.indexes.get(target) is Some(last) else {
    return None
  }
  let parents = Array::make(self.nodes.length(), -1)
  parents[first] = first
  let visited = [first]
  let mut cursor = 0
  while cursor < visited.length() && parents[last] < 0 {
    let current = visited[cursor]
    for child in self.outgoing[current] {
      if parents[child] < 0 {
        parents[child] = current
        visited.push(child)
      }
    }
    cursor += 1
  }
  guard parents[last] >= 0 else { return None }
  let path = []
  let mut current = last
  while current != first {
    path.push(self.nodes[current])
    current = parents[current]
  }
  path.push(source)
  Some(path.rev())
}
