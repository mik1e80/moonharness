///|
test "log redaction masks secrets split across reads and at end of stream" {
  let filter = {
    secrets: prepare_redaction(["key-12", "key", "secret"]),
    lookahead: 6,
    pending: b"",
  }
  let output = @buffer.Buffer()
  for chunk in [b"before ke", b"y-12 and sec", b"ret then key"] {
    output.write_bytesview(filter.redact(chunk[:], at_eof=false)[:])
  }
  output.write_bytesview(filter.redact(b""[:], at_eof=true)[:])
  assert_eq(
    output.to_bytes(),
    b"before [REDACTED] and [REDACTED] then [REDACTED]",
  )
}

///|
test "service environment overrides are copied and confined to known services" {
  let config = @harness.parse_config(
    (
      #|{"version":1,"services":[{"name":"fixture","program":"fixture"}]}
    ),
  )
  let graph = config.validate()
  let values = Map([("EXAMPLE", "value")])
  let supplied = Map([("fixture", values)])
  let checked = checked_environment(graph, supplied)
  values["EXAMPLE"] = "later value"
  assert_eq(checked["fixture"]["EXAMPLE"], "value")
  values["MoonHarness_Run_Id"] = "reserved"
  let accepted = try {
    ignore(checked_environment(graph, supplied))
    true
  } catch {
    _ => false
  }
  assert_false(accepted)
}
