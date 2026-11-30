///|
/// The request body for `session login`.
pub fn login(username~ : String, password~ : String) -> Json {
  let anonymous = { text: "0".repeat(32), }
  call(anonymous, "session", "login", {
    "username": Json::string(username),
    "password": Json::string(password),
  })
}

///|
/// The session id from a `session login` reply. A wrong password raises
/// `CallFailed(PermissionDenied)`.
pub fn parse_login(text : StringView) -> SessionId raise UbusError {
  guard parse_reply(text) is { "ubus_rpc_session": String(id), .. } else {
    raise Malformed("login reply has no session id")
  }
  { text: id, }
}

///|
/// The request body for `session destroy`: ends the session on the router.
pub fn logout(session : SessionId) -> Json {
  call(session, "session", "destroy", {})
}
