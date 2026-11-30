///|
/// The firewall rule that blocks `mac`, named after it so blocking twice
/// gives the same section.
fn block_section_name(mac : @domain.Mac) -> String {
  "eywrt_block_\{mac.compact()}"
}

///|
/// Whether eywrt blocks the device: an enabled rule of its own rejects all
/// traffic the device sends through the router. Rules made elsewhere are not
/// read; eywrt only changes what it created.
pub fn is_blocked(config : Array[@uci.Section], mac : @domain.Mac) -> Bool {
  blocked_macs(config).contains(mac)
}

///|
/// The MACs eywrt blocks, in file order.
pub fn blocked_macs(config : Array[@uci.Section]) -> Array[@domain.Mac] {
  config.filter_map(section => {
    guard section.config == "firewall" &&
      section.kind == "rule" &&
      section.options.get("enabled") != Some(Text("0")) &&
      section.options.get("src_mac") is Some(Text(text)) else {
      return None
    }
    let mac = @domain.Mac::parse(text) catch { _ => return None }
    // Only the rule eywrt made for this MAC counts.
    guard section.name == block_section_name(mac) else { return None }
    Some(mac)
  })
}

///|
/// The configuration wanted when `device` is blocked. The device can still
/// reach the router itself for DHCP and DNS, but nothing beyond it.
pub fn block(
  config : Array[@uci.Section],
  mac : @domain.Mac,
  name? : String,
) -> Array[@uci.Section] {
  let rule : @uci.Section = {
    config: "firewall",
    name: block_section_name(mac),
    kind: "rule",
    options: {
      "name": Text("eywrt: block \{name.unwrap_or("\{mac}")}"),
      "src": Text("*"),
      "dest": Text("*"),
      "src_mac": Text("\{mac}"),
      // fw4 matches only TCP and UDP unless told otherwise.
      "proto": Text("all"),
      "target": Text("REJECT"),
    },
  }
  [..unblock(config, mac), rule]
}

///|
/// The configuration wanted when `mac` is allowed again.
pub fn unblock(
  config : Array[@uci.Section],
  mac : @domain.Mac,
) -> Array[@uci.Section] {
  config.filter(section => {
    !(section.config == "firewall" && section.name == block_section_name(mac))
  })
}
