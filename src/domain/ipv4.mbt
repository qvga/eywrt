///|
/// An IPv4 address.
#derive(Eq, Hash, Compare, Debug)
pub struct Ipv4 {
  priv bits : UInt32
}

///|
/// Dotted quad `a.b.c.d`; each part is 0..255 without leading zeros.
pub fn Ipv4::parse(input : StringView) -> Ipv4 raise ParseError {
  let parts = input.split(".").to_array()
  guard parts.length() == 4 else { raise InvalidIpv4(input.to_owned()) }
  let mut bits : UInt32 = 0
  for part in parts {
    guard parse_decimal(part, max=255) is Some(octet) else {
      raise InvalidIpv4(input.to_owned())
    }
    bits = (bits << 8) | octet.reinterpret_as_uint()
  }
  { bits, }
}

///|
pub impl Show for Ipv4 with fn output(self, logger) {
  let octets = [24, 16, 8, 0].map(shift => {
    ((self.bits >> shift) & 0xFF).to_string()
  })
  logger.write_string(octets.join("."))
}
