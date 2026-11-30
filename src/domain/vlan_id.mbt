///|
/// An 802.1Q VLAN id, 1..4094.
#derive(Eq, Hash, Compare, Debug)
pub struct VlanId {
  value : Int32
}

///|
pub fn VlanId::parse(input : StringView) -> VlanId raise ParseError {
  guard parse_decimal(input, max=4094) is Some(value) && value >= 1 else {
    raise InvalidVlanId(input.to_owned())
  }
  { value, }
}

///|
pub impl Show for VlanId with fn output(self, logger) {
  logger.write_string(self.value.to_string())
}
