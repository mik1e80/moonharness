///|
extern "c" fn guard_current_process() -> Int64 = "mh_cli_guard"

///|
extern "c" fn attach_child(pid : Int32) -> Int64 = "mh_job_attach"

///|
fn describe(value : Int64) -> String {
  let packed = -value
  let operation = match packed >> 32 {
    1L => "OpenProcess"
    2L => "CreateJobObjectW"
    3L => "SetInformationJobObject"
    4L => "AssignProcessToJobObject"
    5L => "verify child process identity"
    _ => "Windows job setup"
  }
  let code = packed & 0xffff_ffffL
  "\{operation}: Windows error \{code}"
}

///|
pub fn guard_cli() -> String? {
  let result = guard_current_process()
  if result < 0L {
    Some(describe(result))
  } else {
    None
  }
}

///|
pub fn attach(pid : Int32) -> Result[Int64, String] {
  let result = attach_child(pid)
  if result < 0L {
    Err(describe(result))
  } else {
    Ok(result)
  }
}
