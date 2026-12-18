///|
extern "c" fn attach_job(pid : Int32) -> Int64 = "mh_job_attach"

///|
extern "c" fn terminate_job(handle : Int64) -> Int32 = "mh_job_stop"

///|
extern "c" fn job_count(handle : Int64) -> Int32 = "mh_job_count"

///|
extern "c" fn close_job(handle : Int64) -> Unit = "mh_job_close"

///|
async fn finish_job(handle : Int64) -> Unit {
  guard handle > 0L else { return }
  let error = terminate_job(handle)
  guard error == 0 else { fail("TerminateJobObject: Windows error \{error}") }
  let empty = @async.with_timeout_opt(2000, async fn() {
    for ;; {
      let count = job_count(handle)
      guard count >= 0 else {
        fail("QueryInformationJobObject: Windows error \{-count}")
      }
      if count == 0 {
        break
      }
      @async.sleep(10)
    }
  })
  guard empty is Some(_) else { fail("Windows job still has active processes") }
}
