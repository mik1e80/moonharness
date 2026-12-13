///|
async fn read_ready_port(path : String) -> Int32 {
  guard @fs.kind(path, follow_symlink=false) is Regular else {
    fail("readiness port announcement must be a regular file")
  }
  let file = @fs.open(path, mode=ReadOnly)
  defer file.close()
  guard file.kind() is Regular else {
    fail("readiness port announcement must be a regular file")
  }
  let size = file.size()
  guard size >= 1L && size <= 7L else {
    fail("expected a decimal readiness port")
  }
  let bytes = file.read_exactly_at(size.to_int(), position=0L)
  let length = bytes.length()
  let digits = if bytes[length - 1] != b'\n' {
    length
  } else if length >= 2 && bytes[length - 2] == b'\r' {
    length - 2
  } else {
    length - 1
  }
  guard digits >= 1 && digits <= 5 else {
    fail("expected a decimal readiness port")
  }
  let mut port = 0
  for i in 0..<digits {
    let byte = bytes[i]
    guard byte >= b'0' && byte <= b'9' else {
      fail("expected a decimal readiness port")
    }
    port = port * 10 + byte.to_int() - b'0'.to_int()
  }
  guard port > 0 && port <= 65535 else {
    fail("announced readiness port must be in 1..65535")
  }
  port
}
