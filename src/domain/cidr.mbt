///|
/// An interface address with prefix length, for example `192.168.20.1/24`.
/// Host bits may be set: this is the router's own address in the subnet.
#derive(Eq, Hash, Debug)
pub struct Cidr {
  address : Ipv4
  prefix : Int32
}

///|
pub fn Cidr::parse(input : StringView) -> Cidr raise ParseError {
  guard input.split("/").to_array() is [address_text, prefix_text] &&
    parse_decimal(prefix_text, max=32) is Some(prefix) else {
    raise InvalidCidr(input.to_owned())
  }
  let address = Ipv4::parse(address_text) catch {
    _ => raise InvalidCidr(input.to_owned())
  }
  { address, prefix, }
}

///|
/// The prefix as a dotted netmask, as UCI's `netmask` option expects.
pub fn Cidr::netmask(self : Cidr) -> Ipv4 {
  // Shifting a 32-bit value by 32 is not defined, so /0 is handled apart.
  let bits : UInt32 = if self.prefix == 0 {
    0
  } else {
    0xFFFFFFFFU << (32 - self.prefix)
  }
  { bits, }
}

///|
pub impl Show for Cidr with fn output(self, logger) {
  logger.write_string("\{self.address}/\{self.prefix}")
}

///|
/// The first address of the subnet: the address with the host bits cleared.
pub fn Cidr::network(self : Cidr) -> Ipv4 {
  { bits: self.address.bits & self.netmask().bits, }
}

///|
/// The last address of the subnet: the address with the host bits set.
pub fn Cidr::broadcast(self : Cidr) -> Ipv4 {
  { bits: self.address.bits | self.netmask().bits.lnot(), }
}

///|
/// Whether the two subnets share any address.
pub fn Cidr::overlaps(self : Cidr, other : Cidr) -> Bool {
  // Compare both under the shorter prefix, the larger of the two subnets.
  let wider = if self.prefix <= other.prefix { self } else { other }
  let mask = wider.netmask().bits
  (self.address.bits & mask) == (other.address.bits & mask)
}
