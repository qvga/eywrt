///|
test "mac is stored lower-case with colons" {
  inspect(@domain.Mac::parse("AA:BB:CC:DD:EE:FF"), content="aa:bb:cc:dd:ee:ff")
  inspect(@domain.Mac::parse("00-1a-2B-3c-4D-5e"), content="00:1a:2b:3c:4d:5e")
}

///|
test "mac written in two notations is the same device" {
  assert_eq(
    @domain.Mac::parse("AA-BB-CC-DD-EE-FF"),
    @domain.Mac::parse("aa:bb:cc:dd:ee:ff"),
  )
}

///|
test "mac compact form has no separators" {
  inspect(
    @domain.Mac::parse("AA:BB:CC:00:11:22").compact(),
    content="aabbcc001122",
  )
}

///|
test "mac with wrong shape is rejected" {
  for
    input in [
      "", "aa:bb:cc:dd:ee", "aa:bb:cc:dd:ee:ff:00", "aa:bb-cc:dd:ee:ff", "aa:bb:cc:dd:ee:fg",
      "a:bb:cc:dd:ee:ff", "aaa:bb:cc:dd:ee:ff", "aabbccddeeff", "aa:bb:cc:dd:ee:ff ",
    ] {
    assert_eq(rejected(() => @domain.Mac::parse(input)), InvalidMac(input))
  }
}
