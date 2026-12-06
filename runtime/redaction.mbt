///|
priv struct LogFilter {
  secrets : Array[Bytes]
  lookahead : Int32
  mut pending : Bytes
}

///|
fn prepare_redaction(values : Array[String]) -> Array[Bytes] raise {
  guard values.length() <= 16 else {
    fail("at most 16 log redaction values are supported")
  }
  let secrets = values.filter_map(value => {
    if value.is_empty() {
      None
    } else {
      Some(@utf8.encode(value))
    }
  })
  guard secrets.all(value => value.length() <= 512) else {
    fail("a log redaction value exceeds 512 UTF-8 bytes")
  }
  secrets.sort_by((left, right) => right.length().compare(left.length()))
  secrets
}

///|
fn LogFilter::redact(
  self : LogFilter,
  chunk : BytesView,
  at_eof~ : Bool,
) -> Bytes {
  if self.secrets.is_empty() {
    return chunk.to_owned()
  }
  let joined = @buffer.Buffer()
  joined.write_bytesview(self.pending[:])
  joined.write_bytesview(chunk)
  let data = joined.to_bytes()
  let boundary = if at_eof {
    data.length()
  } else {
    data.length() - self.lookahead + 1
  }
  let output = @buffer.Buffer()
  let mut cursor = 0
  while cursor < boundary {
    let matched = self.secrets
      .iter()
      .find_first(secret => {
        let end = cursor + secret.length()
        end <= data.length() && data[cursor:end] == secret[:]
      })
    if matched is Some(secret) {
      output.write_bytesview(b"[REDACTED]")
      cursor += secret.length()
    } else {
      output.write_byte(data[cursor])
      cursor += 1
    }
  }
  self.pending = data[cursor:].to_owned()
  output.to_bytes()
}
