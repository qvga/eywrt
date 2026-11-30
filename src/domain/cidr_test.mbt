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

///|
test "cidr network and broadcast are the ends of the subnet" {
  let cidr = @domain.Cidr::parse("192.168.20.1/24")
  inspect(cidr.network(), content="192.168.20.0")
  inspect(cidr.broadcast(), content="192.168.20.255")
  let small = @domain.Cidr::parse("10.0.0.77/26")
  inspect(small.network(), content="10.0.0.64")
  inspect(small.broadcast(), content="10.0.0.127")
  let all = @domain.Cidr::parse("10.1.2.3/0")
  inspect(all.network(), content="0.0.0.0")
  inspect(all.broadcast(), content="255.255.255.255")
}

///|
test "subnets overlap when one contains the other's start" {
  let lan = @domain.Cidr::parse("192.168.1.1/24")
  assert_true(lan.overlaps(@domain.Cidr::parse("192.168.1.200/24")))
  assert_true(lan.overlaps(@domain.Cidr::parse("192.168.0.1/16")))
  assert_true(@domain.Cidr::parse("192.168.0.1/16").overlaps(lan))
  assert_true(lan.overlaps(@domain.Cidr::parse("192.168.1.128/25")))
  assert_false(lan.overlaps(@domain.Cidr::parse("192.168.2.1/24")))
  assert_false(lan.overlaps(@domain.Cidr::parse("10.0.0.1/8")))
}
