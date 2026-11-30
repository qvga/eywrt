///|
test "cidr keeps the router address and prefix" {
  let cidr = @domain.Cidr::parse("192.168.20.1/24")
  inspect(cidr, content="192.168.20.1/24")
  inspect(cidr.address, content="192.168.20.1")
  inspect(cidr.prefix, content="24")
}

///|
test "cidr netmask matches the prefix" {
  inspect(
    @domain.Cidr::parse("192.168.20.1/24").netmask(),
    content="255.255.255.0",
  )
  inspect(@domain.Cidr::parse("10.0.0.1/23").netmask(), content="255.255.254.0")
  inspect(@domain.Cidr::parse("10.0.0.1/0").netmask(), content="0.0.0.0")
  inspect(
    @domain.Cidr::parse("10.0.0.1/32").netmask(),
    content="255.255.255.255",
  )
}

///|
test "cidr with wrong shape is rejected" {
  for
    input in [
      "", "192.168.1.1", "192.168.1.1/", "192.168.1.1/33", "192.168.1.1/-1", "192.168.1.1/024",
      "x/24", "1.2.3.4/24/1", "1.2.3/24",
    ] {
    assert_eq(rejected(() => @domain.Cidr::parse(input)), InvalidCidr(input))
  }
}
