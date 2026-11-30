///|
test "network name accepts short lower-case names" {
  for input in ["guest", "iot", "lab_2", "a", "abcdefghijk"] {
    inspect(@domain.NetworkName::parse(input), content=input)
  }
}

///|
test "network name that UCI or the firewall cannot use is rejected" {
  for
    input in [
      "", "Guest", "2lab", "_x", "my-net", "my net", "abcdefghijkl", "gäst",
    ] {
    assert_eq(
      rejected(() => @domain.NetworkName::parse(input)),
      InvalidNetworkName(input),
    )
  }
}
