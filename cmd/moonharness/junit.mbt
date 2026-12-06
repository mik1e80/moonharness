///|
fn escape_xml(text : String) -> String {
  let result = StringBuilder()
  for c in text {
    match c {
      '&' => result.write_string("&amp;")
      '<' => result.write_string("&lt;")
      '>' => result.write_string("&gt;")
      '"' => result.write_string("&quot;")
      '\'' => result.write_string("&apos;")
      _ if c == '\t' ||
        c == '\r' ||
        c == '\n' ||
        (c >= ' ' && c != '\uFFFE' && c != '\uFFFF') => result.write_char(c)
      _ => ()
    }
  }
  result.to_string()
}

///|
fn junit_report(report : Json) -> String raise {
  guard report
    is {
      "version": Number(1, ..),
      "run_id": String(id),
      "success": success,
      ..
    } else {
    fail("expected a MoonHarness version 1 report")
  }
  guard success is (True | False) else {
    fail("expected a report success boolean")
  }
  let ok = success is True
  let failures = if ok { 0 } else { 1 }
  let body = match report {
    {
      "success": false,
      "failure": { "phase": String(phase), "message": String(message), .. },
      ..
    } =>
      "<failure type=\"\{escape_xml(phase)}\">\{escape_xml(message)}</failure>"
    _ if !ok => "<failure>MoonHarness session failed</failure>"
    _ => ""
  }
  "<testsuite name=\"MoonHarness\" tests=\"1\" failures=\"\{failures}\"><testcase classname=\"MoonHarness\" name=\"\{escape_xml(id)}\">\{body}</testcase></testsuite>"
}
