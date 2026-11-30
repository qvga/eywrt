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
  /// Staging and applying. The operations stay with the write: the staging
  /// reply is checked against their number.
  Busy(Array[@uci.Op])
  /// The router applied the operations and restores the previous
  /// configuration unless it gets the confirmation in time. `tries` counts
  /// confirmations that could not reach the router.
  Confirming(Array[@uci.Op], tries~ : Int32)
  WriteFailed(String)
}

///|
/// Whether a write is on its way; no other change may start meanwhile.
fn Write::in_progress(self : Write) -> Bool {
  self is (Busy(_) | Confirming(_, ..))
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
  /// Time to send the confirmation of an applied write.
  ConfirmNow
  Confirmed(Result[String, Error])
  Logout
  /// A reply nobody needs to act on, such as the answer to `session destroy`.
  Ignored
}
