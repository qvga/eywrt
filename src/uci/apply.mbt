///|
/// Writes all staged changes to the router and reloads the services that
/// use them. The router restores the previous configuration unless
/// `confirm_request` arrives within `timeout` seconds.
pub fn apply_request(session : @ubus.SessionId, timeout~ : Int32) -> Json {
  @ubus.call(session, "uci", "apply", {
    "rollback": true,
    "timeout": Json::number(timeout.to_double()),
  })
}

///|
/// Keeps the configuration written by the last apply.
pub fn confirm_request(session : @ubus.SessionId) -> Json {
  @ubus.call(session, "uci", "confirm", {})
}

///|
/// Drops the staged, not yet applied changes of one config.
pub fn revert_request(session : @ubus.SessionId, config~ : String) -> Json {
  @ubus.call(session, "uci", "revert", { "config": Json::string(config) })
}
