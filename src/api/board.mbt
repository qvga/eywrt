///|
/// What the router says about itself (`system board`).
#derive(Eq, Debug)
pub struct Board {
  hostname : String
  model : String
  /// For example "OpenWrt 24.10.8 r29233-443ec4032a".
  release : String
}

///|
pub fn board_request(session : @ubus.SessionId) -> Json {
  @ubus.call(session, "system", "board", {})
}

///|
pub fn parse_board(data : Json) -> Board raise @ubus.UbusError {
  guard data
    is {
      "hostname": String(hostname),
      "model": String(model),
      "release": { "description": String(release), .. },
      ..
    } else {
    raise @ubus.Malformed("system board reply lacks hostname, model or release")
  }
  { hostname, model, release, }
}
