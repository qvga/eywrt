///|
test "vlan id accepts 1 to 4094" {
  inspect(@domain.VlanId::parse("1"), content="1")
  inspect(@domain.VlanId::parse("20"), content="20")
  inspect(@domain.VlanId::parse("4094").value, content="4094")
}

///|
test "vlan id outside 1 to 4094 is rejected" {
  for input in ["", "0", "4095", "-1", "020", "1a", " 20"] {
    assert_eq(
      rejected(() => @domain.VlanId::parse(input)),
      InvalidVlanId(input),
    )
  }
}
