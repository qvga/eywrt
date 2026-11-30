///|
/// A MAC address, stored lower-case and colon-separated: `aa:bb:cc:dd:ee:ff`.
#derive(Eq, Hash, Compare, Debug)
pub struct Mac {
  priv text : String
}

///|
/// Accepts `:` or `-` as separator (one kind per address), any letter case.
pub fn Mac::parse(input : StringView) -> Mac raise ParseError {
  let separator = if input.contains(":") { ":" } else { "-" }
  let groups = input.split(separator).to_array()
  guard groups.length() == 6 && groups.all(is_hex_pair) else {
    raise InvalidMac(input.to_owned())
  }
  { text: groups.join(":").to_lower(), }
}

///|
fn is_hex_pair(group : StringView) -> Bool {
  group
  is [
    '0'..<='9'
    | 'a'..<='f'
    | 'A'..<='F',
    '0'..<='9'
    | 'a'..<='f'
    | 'A'..<='F',
  ]
}

///|
/// Hex digits without separators, for UCI section names: `aabbccddeeff`.
pub fn Mac::compact(self : Mac) -> String {
  self.text.replace_all(old=":", new="")
}

///|
pub impl Show for Mac with fn output(self, logger) {
  logger.write_string(self.text)
}
