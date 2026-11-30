///|
test "wireguard key accepts 32 bytes of base64" {
  // Example private key from the WireGuard quick-start documentation.
  let example = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
  inspect(@domain.WgKey::parse(example), content=example)
  let zeros = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
  inspect(@domain.WgKey::parse(zeros), content=zeros)
}

///|
test "wireguard key with wrong length or encoding is rejected" {
  for
    input in [
      "",
      // 43 characters: padding missing
       "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
      // 33 bytes
       "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
      // last character sets bits beyond the 32nd byte (non-canonical)
       "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB=", "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA!=",
      "AAAA",
    ] {
    assert_eq(rejected(() => @domain.WgKey::parse(input)), InvalidWgKey(input))
  }
}
