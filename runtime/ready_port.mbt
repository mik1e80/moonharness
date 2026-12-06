///|
async fn read_ready_port(path : String) -> Int32 {
  guard @fs.kind(path, follow_symlink=false) is Regular else {
    fail("readiness port announcement must be a regular file")
  }
  let file = @fs.open(path, mode=ReadOnly)
  defer file.close()
  let buffer = FixedArray::make(8, b'\x00')
  let size = file.read_at(buffer, position=0L)
  guard size > 0 && size < buffer.length() else {
    fail("expected a decimal readiness port")
  }
  let mut port = 0
  for i in 0..<size {
    let byte = buffer[i]
    if byte == b'\n' && i == size - 1 {
      break
    }
    guard byte >= b'0' && byte <= b'9' && i < 5 else {
      fail("expected a decimal readiness port")
    }
    port = port * 10 + byte.to_int() - b'0'.to_int()
  }
  guard port > 0 && port <= 65535 else {
    fail("announced readiness port must be in 1..65535")
  }
  port
}
