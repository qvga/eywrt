///|
/// Raised when outside text is not a valid domain value. Carries the input.
#derive(Debug, Eq)
pub(all) suberror ParseError {
  InvalidMac(String)
  InvalidIpv4(String)
  InvalidCidr(String)
  InvalidVlanId(String)
  InvalidWgKey(String)
  InvalidHostname(String)
  InvalidNetworkName(String)
}
