///|
/// Strict unsigned decimal: digits only, no sign, no leading zeros, at most `max`.
fn parse_decimal(text : StringView, max~ : Int32) -> Int32? {
  if text.length() == 0 || (text.length() > 1 && text is ['0', ..]) {
    return None
  }
  let mut value = 0
  for c in text {
    guard c is ('0'..<='9') else { return None }
    value = value * 10 + (c.to_int() - '0'.to_int())
    if value > max {
      return None
    }
  }
  Some(value)
}
