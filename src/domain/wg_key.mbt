///|
/// A WireGuard key: 32 bytes in canonical base64 (44 characters).
#derive(Eq, Hash, Debug)
pub struct WgKey {
  priv text : String
}

///|
pub fn WgKey::parse(input : StringView) -> WgKey raise ParseError {
  let text = input.to_owned()
  let bytes = @base64.decode(input) catch { _ => raise InvalidWgKey(text) }
  // Re-encoding rejects keys whose last character sets unused bits.
  guard bytes.length() == 32 && @base64.encode(bytes) == text else {
    raise InvalidWgKey(text)
  }
  { text, }
}

///|
pub impl Show for WgKey with fn output(self, logger) {
  logger.write_string(self.text)
}
