///|
test "lease time is shown in hours and minutes" {
  inspect(format_lease(Some(43184)), content="11 h 59 min")
  inspect(format_lease(Some(7200)), content="2 h 0 min")
  inspect(format_lease(Some(3600)), content="1 h 0 min")
  inspect(format_lease(Some(3599)), content="59 min")
  inspect(format_lease(Some(60)), content="1 min")
  inspect(format_lease(Some(59)), content="under 1 min")
  inspect(format_lease(Some(0)), content="under 1 min")
}

///|
test "lease without expiry says so" {
  inspect(format_lease(None), content="does not expire")
}
