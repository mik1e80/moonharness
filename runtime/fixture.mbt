///|
#borrow(wide, path)
extern "c" fn pin_dir_raw(wide : String, path : Bytes) -> Int64 = "mh_pin_dir"

///|
extern "c" fn unpin_dir(handle : Int64) -> Unit = "mh_unpin_dir"

///|
extern "c" fn clear_posix(parent : Int64, dir : Int64) -> Int32 = "mh_clear_posix"

///|
fn pin_dir(path : String) -> Int64 raise {
  guard !path.contains("\u0000") else { fail("invalid directory path") }
  let terminated = path + "\u0000"
  let handle = pin_dir_raw(terminated, @utf8.encode(terminated))
  guard handle >= 0L else { fail("cannot pin directory: OS error \{-handle}") }
  handle
}

///|
async fn clear_locked(path : String, depth : Int32) -> Unit {
  guard depth <= 128 else { fail("fixture directory nesting exceeds limit") }
  for name in @fs.readdir(path, include_hidden=true, include_special=false) {
    let child = path + "/" + name
    match @fs.kind(child, follow_symlink=false) {
      Directory => {
        let lock = pin_dir(child)
        {
          defer unpin_dir(lock)
          clear_locked(child, depth + 1)
        }
        @fs.rmdir(child)
      }
      SymLink => fail("refusing to traverse fixture reparse point")
      _ => @fs.remove(child)
    }
  }
}

///|
async fn clear_fixture(parent : Int64, dir : Int64, path : String) -> Unit {
  if @async.platform is Windows {
    clear_locked(path, 0)
  } else {
    let error = clear_posix(parent, dir)
    guard error == 0 else { fail("fixture cleanup: OS error \{error}") }
  }
}
