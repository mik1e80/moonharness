///|
#cfg(not(platform="linux"))
fn launch_command(
  program : String,
  args : Array[String],
) -> (String, Array[String]) {
  (program, args)
}

///|
#cfg(not(platform="linux"))
async fn stop_process(process : @process.Process, grace : Int32) -> Int32? {
  process.cancel()
  @async.with_timeout_opt(grace + 2000, () => process.wait())
}

///|
#cfg(not(platform="linux"))
fn enable_orphan_reaping() -> Unit {
  ()
}
