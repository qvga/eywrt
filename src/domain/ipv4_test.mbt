///|
test "ipv4 keeps its dotted form" {
  for input in ["192.168.1.1", "0.0.0.0", "255.255.255.255", "10.0.20.254"] {
    assert_eq("\{@domain.Ipv4::parse(input)}", input)
  }
}

///|
test "ipv4 with wrong shape is rejected" {
  for
    input in [
      "", "1.2.3", "1.2.3.4.5", "256.1.1.1", "01.2.3.4", "1.2.3.-4", "1.2.3.a", " 1.2.3.4",
      "1..3.4", "+1.2.3.4", "1.2.3.4.",
    ] {
    assert_eq(rejected(() => @domain.Ipv4::parse(input)), InvalidIpv4(input))
  }
}

///|
test "ipv4 order follows numeric value" {
  assert_true(
    @domain.Ipv4::parse("10.0.0.9") < @domain.Ipv4::parse("10.0.0.10"),
  )
}
