///|
/// The config files the app reads and changes. Wireless is left out: a
/// router without Wi-Fi has no such file, and reading it would fail.
let configs : Array[String] = ["dhcp", "firewall", "network"]

///|
/// One request that reads every section of every config the app uses.
pub fn config_request(session : @ubus.SessionId) -> Json {
  @ubus.batch(
    configs.map(config => {
      @ubus.call(session, "uci", "get", { "config": Json::string(config) })
    }),
  )
}

///|
/// All sections in a reply to `config_request`, config by config, each in
/// file order.
pub fn parse_config(
  text : StringView,
) -> Array[@uci.Section] raise @ubus.UbusError {
  let replies = @ubus.parse_batch(text, count=configs.length())
  let sections = []
  for index, config in configs {
    sections.append(@uci.parse_sections(config~, replies[index]))
  }
  sections
}
