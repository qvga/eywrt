///|
/// The name of a logical network: a UCI interface name that is also used
/// as its firewall zone name. Lower-case letter first, then lower-case
/// letters, digits or `_`; 11 characters at most, the firewall's limit for
/// zone names.
#derive(Eq, Hash, Debug)
pub struct NetworkName {
  priv text : String
}

///|
pub fn NetworkName::parse(input : StringView) -> NetworkName raise ParseError {
  guard input.length() is (1..<=11) &&
    input is ['a'..<='z', ..] &&
    input.iter().all(c => c is ('a'..<='z' | '0'..<='9' | '_')) else {
    raise InvalidNetworkName(input.to_owned())
  }
  { text: input.to_owned(), }
}

///|
pub impl Show for NetworkName with fn output(self, logger) {
  logger.write_string(self.text)
}
