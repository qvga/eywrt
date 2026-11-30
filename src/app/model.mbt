///|
/// The login form. The password lives here only until login succeeds.
#derive(Eq)
struct Login {
  username : String
  password : String
  error : String?
  busy : Bool
}

///|
fn Login::empty(error? : String) -> Login {
  { username: "root", password: "", error, busy: false, }
}

///|
/// Data that comes from the router.
#derive(Eq)
enum Remote[T] {
  Loading
  Ready(T)
  Failed(String)
}

///|
/// A configuration change on its way to the router. Only one runs at a time.
#derive(Eq)
enum Write {
  Idle
  /// The operations that were staged; they stay here until the router
  /// confirmed them, so a failure knows which configs to revert.
  Busy(Array[@uci.Op])
  WriteFailed(String)
}

///|
/// What a logged-in user sees. A session exists exactly when this exists.
#derive(Eq)
struct Dashboard {
  session : @ubus.SessionId
  board : Remote[@api.Board]
  devices : Remote[Array[@api.Device]]
  /// The sections of the dhcp, firewall and network configs.
  config : Remote[Array[@uci.Section]]
  write : Write
}

///|
#derive(Eq)
enum Model {
  LoggedOut(Login)
  LoggedIn(Dashboard)
}

///|
enum Msg {
  EditUsername(String)
  EditPassword(String)
  Submit
  LoginReplied(Result[String, Error])
  BoardReplied(Result[String, Error])
  RefreshDevices
  DevicesReplied(Result[String, Error])
  ConfigReplied(Result[String, Error])
  /// Give the device a reservation for the address it has now.
  Reserve(@api.Device)
  /// Remove the reservation stored in the named section.
  Unreserve(String)
  /// Reject everything the device sends through the router.
  Block(@domain.Mac, String?)
  /// Remove the block of a device.
  Allow(@domain.Mac)
  /// The three steps of a write, in order.
  Staged(Result[String, Error])
  Applied(Result[String, Error])
  Confirmed(Result[String, Error])
  /// The staged changes of a failed write were dropped.
  Reverted
  Logout
  /// A reply nobody needs to act on, such as the answer to `session destroy`.
  Ignored
}
