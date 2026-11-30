///|
test "hostname accepts dns labels" {
  for input in ["nas", "living-room-tv", "Printer2", "nas.lan", "a"] {
    inspect(@domain.Hostname::parse(input), content=input)
  }
}

///|
test "hostname with invalid label is rejected" {
  let label64 = "a".repeat(64)
  let too_long = [ for _ in 0..<64 => "abc" ].join(".") // 255 characters
  for
    input in [
      "", "-nas", "nas-", "my nas", "a..b", ".nas", "nas.", "nås", "nas_1", label64,
      too_long,
    ] {
    assert_eq(
      rejected(() => @domain.Hostname::parse(input)),
      InvalidHostname(input),
    )
  }
}
