///|
/// The config files the app reads and changes. Wireless is left out: a
/// router without Wi-Fi has no such file, and reading it would fail.
let configs : Array[String] = ["dhcp", "firewall", "network"]

///|
/// One request that reads every section of every config the app uses, as
/// the router has it. It first drops changes staged in this session: when
/// the router rolls an apply back, rpcd puts the undone changes back into
/// the session, and reads in the session would show them. Send it only
/// while no write is staging.
pub fn config_request(session : @ubus.SessionId) -> Json {
  let reverts = configs.map(config => @uci.revert_request(session, config~))
  let reads = configs.map(config => {
    @ubus.call(session, "uci", "get", { "config": Json::string(config) })
  })
  @ubus.batch([..reverts, ..reads])
}

///|
/// All sections in a reply to `config_request`, config by config, each in
/// file order.
pub fn parse_config(
  text : StringView,
) -> Array[@uci.Section] raise @ubus.UbusError {
  let count = configs.length()
  let replies = @ubus.parse_batch(text, count=2 * count)
  let sections = []
  for index, config in configs {
    sections.append(@uci.parse_sections(config~, replies[count + index]))
  }
  sections
}
