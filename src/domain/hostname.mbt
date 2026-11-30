///|
/// A DNS hostname: labels of letters, digits and `-`, 1..63 characters each,
/// not starting or ending with `-`; 253 characters at most.
#derive(Eq, Hash, Debug)
pub struct Hostname {
  priv text : String
}

///|
pub fn Hostname::parse(input : StringView) -> Hostname raise ParseError {
  guard input.length() <= 253 && input.split(".").all(is_dns_label) else {
    raise InvalidHostname(input.to_owned())
  }
  { text: input.to_owned(), }
}

///|
fn is_dns_label(label : StringView) -> Bool {
  label.length() is (1..<=63) &&
  !(label is ['-', ..] || label is [.., '-']) &&
  label.iter().all(c => c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '-'))
}

///|
pub impl Show for Hostname with fn output(self, logger) {
  logger.write_string(self.text)
}
