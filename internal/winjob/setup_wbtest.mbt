///|
test "job setup errors retain operation and unsigned Windows code" {
  assert_eq(describe(-0x1_0000_0005L), "OpenProcess: Windows error 5")
  assert_eq(describe(-0x2_0000_0008L), "CreateJobObjectW: Windows error 8")
  assert_eq(
    describe(-0x3_0000_0057L),
    "SetInformationJobObject: Windows error 87",
  )
  assert_eq(
    describe(-0x4_ffff_ffffL),
    "AssignProcessToJobObject: Windows error 4294967295",
  )
}
