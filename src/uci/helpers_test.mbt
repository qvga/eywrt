///|
let session : @ubus.SessionId = try! @ubus.parse_login(
  (
    #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa"}]}
  ),
)

///|
/// The params of a request: [session, object, procedure, args].
fn params(request : Json) -> Json raise {
  guard request is { "method": "call", "params": params, .. } else {
    fail("not a ubus call")
  }
  params
}

///|
/// A `host` section in `dhcp` with text options.
fn host(name : String, options : Map[String, String]) -> @uci.Section {
  {
    config: "dhcp",
    name,
    kind: "host",
    options: Map::from_iter(
      options.iter().map(pair => (pair.0, @uci.Text(pair.1))),
    ),
  }
}
