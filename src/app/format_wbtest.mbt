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

///|
fn ips(texts : Array[String]) -> Array[@domain.Ipv4] raise {
  texts.map(text => @domain.Ipv4::parse(text))
}

///|
test "summary names the count, the lowest and highest address, and the reserved count" {
  // Not in address order: the offline reservation .20 is listed last.
  let addresses = ips([
    "192.168.1.145", "192.168.1.146", "192.168.1.147", "192.168.1.148", "192.168.1.20",
  ])
  inspect(
    summary_line(addresses, 3),
    content="5 entries · 192.168.1.20 – 192.168.1.148 · 3 reserved",
  )
}

///|
test "summary of one entry shows one address" {
  inspect(
    summary_line(ips(["192.168.1.9"]), 0),
    content="1 entry · 192.168.1.9 · 0 reserved",
  )
}

///|
test "summary of an empty list has no address" {
  inspect(summary_line([], 0), content="0 entries · 0 reserved")
}
