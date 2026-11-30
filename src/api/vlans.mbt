///|
/// How a switch port carries a VLAN.
#derive(Eq, Debug)
pub(all) enum PortMode {
  /// Not a member.
  Off
  /// Frames leave without a tag; untagged frames arriving on the port belong
  /// to this VLAN. A port is untagged in at most one VLAN.
  Untagged
  /// Frames carry the VLAN tag.
  Tagged
}

///|
/// One VLAN on the bridge, with the network that uses it.
#derive(Eq, Debug)
pub struct Vlan {
  id : @domain.VlanId
  /// The `bridge-vlan` section.
  section : String
  /// The mode of every bridge port, in bridge port order.
  ports : Array[(String, PortMode)]
  /// The interface whose device is this VLAN, and its address.
  network : String?
  address : @domain.Cidr?
  /// Created by eywrt, so eywrt may delete it.
  managed : Bool
}

///|
/// The bridge that carries the LAN ports, and its VLANs by id.
#derive(Eq, Debug)
pub struct Switch {
  bridge : String
  ports : Array[String]
  vlans : Array[Vlan]
}

///|
/// Why a VLAN change cannot be made.
#derive(Eq, Debug)
pub(all) suberror VlanError {
  /// No bridge device to put VLANs on.
  NoBridge
  /// The VLAN id is used already, or reserved for the LAN.
  IdTaken(@domain.VlanId)
  /// An interface or firewall zone has this name already.
  NameTaken(@domain.NetworkName)
  /// The subnet overlaps the subnet of this network.
  AddressOverlaps(String)
  /// The router's address is the subnet's first or last address.
  NotAHostAddress(@domain.Cidr)
  /// The subnet is smaller than /24 or larger than /16.
  PrefixOutOfRange(@domain.Cidr)
  /// The VLAN does not exist.
  UnknownVlan(@domain.VlanId)
  /// The VLAN was not created by eywrt.
  NotManaged(@domain.VlanId)
}

///|
/// A text option of a section.
fn text_of(section : @uci.Section, key : String) -> String? {
  match section.options.get(key) {
    Some(Text(text)) => Some(text)
    _ => None
  }
}

///|
/// A list option of a section; a text option counts as a space-separated list.
fn list_of(section : @uci.Section, key : String) -> Array[String] {
  match section.options.get(key) {
    Some(List(items)) => items
    Some(Text(text)) =>
      text
      .split(" ")
      .filter(part => part != "")
      .map(part => part.to_owned())
      .to_array()
    None => []
  }
}

///|
fn section_is(section : @uci.Section, config : String, kind : String) -> Bool {
  section.config == config && section.kind == kind
}

///|
/// The bridge the LAN interface uses, or else the first bridge.
fn find_bridge(config : Array[@uci.Section]) -> @uci.Section? {
  let bridges = config.filter(section => {
    section_is(section, "network", "device") &&
    text_of(section, "type") == Some("bridge")
  })
  let lan_device = config
    .search_by(section => {
      section_is(section, "network", "interface") && section.name == "lan"
    })
    .bind(index => text_of(config[index], "device"))
    .map(device => device.split(".").next().unwrap().to_owned())
  let by_lan = lan_device.bind(device => {
    bridges.search_by(bridge => text_of(bridge, "name") == Some(device))
  })
  match by_lan {
    Some(index) => Some(bridges[index])
    None => bridges.get(0)
  }
}

///|
/// The router address of an interface, from `ipaddr` with `netmask`, or
/// from `ipaddr` written with a prefix.
fn address_of(interface : @uci.Section) -> @domain.Cidr? {
  guard text_of(interface, "ipaddr") is Some(ip) else { return None }
  if ip.contains("/") {
    return Some(@domain.Cidr::parse(ip)) catch { _ => None }
  }
  let netmask = @domain.Ipv4::parse(text_of(interface, "netmask").unwrap_or("")) catch {
    _ => return None
  }
  for prefix in 0..<=32 {
    let cidr = @domain.Cidr::parse("\{ip}/\{prefix}") catch { _ => return None }
    if cidr.netmask() == netmask {
      return Some(cidr)
    }
  }
  None
}

///|
/// How netifd reads a bridge-vlan port: `u` untagged, otherwise tagged.
fn mode_of(flags : String) -> PortMode {
  if flags.contains("u") {
    Untagged
  } else {
    Tagged
  }
}

///|
/// The mode of each bridge port in one bridge-vlan section.
fn port_modes(
  section : @uci.Section,
  ports : Array[String],
) -> Array[(String, PortMode)] {
  let members : Map[String, PortMode] = Map([])
  for spec in list_of(section, "ports") {
    let parts = spec.split(":").map(part => part.to_owned()).to_array()
    members[parts[0]] = mode_of(parts.get(1).unwrap_or(""))
  }
  ports.map(port => (port, members.get(port).unwrap_or(Off)))
}

///|
/// The `ports` option for these modes: untagged ports also get the PVID flag.
fn port_specs(modes : Array[(String, PortMode)]) -> Array[String] {
  modes.filter_map(pair => {
    match pair.1 {
      Off => None
      Untagged => Some("\{pair.0}:u*")
      Tagged => Some("\{pair.0}:t")
    }
  })
}

///|
fn vlan_section_name(id : @domain.VlanId) -> String {
  "eywrt_vlan_\{id}"
}

///|
/// The names of the sections eywrt creates for a network, by config.
fn owned_sections(network : String) -> Array[(String, String)] {
  [
    ("network", network),
    ("dhcp", "eywrt_dhcp_\{network}"),
    ("firewall", "eywrt_zone_\{network}"),
    ("firewall", "eywrt_\{network}_dhcp"),
    ("firewall", "eywrt_\{network}_dns"),
    ("firewall", "eywrt_fwd_\{network}"),
  ]
}

///|
/// The bridge and its VLANs as the configuration describes them.
pub fn switch_of(config : Array[@uci.Section]) -> Switch? {
  guard find_bridge(config) is Some(bridge_section) &&
    text_of(bridge_section, "name") is Some(bridge) else {
    return None
  }
  let ports = list_of(bridge_section, "ports")
  let vlans = config.filter_map(section => {
    guard section_is(section, "network", "bridge-vlan") &&
      text_of(section, "device") == Some(bridge) else {
      return None
    }
    let id = @domain.VlanId::parse(text_of(section, "vlan").unwrap_or("")) catch {
      _ => return None
    }
    let device = "\{bridge}.\{id}"
    let interface = config
      .search_by(other => {
        section_is(other, "network", "interface") &&
        text_of(other, "device") == Some(device)
      })
      .map(index => config[index])
    let network = interface.map(interface => interface.name)
    let managed = section.name == vlan_section_name(id) &&
      network is Some(name) &&
      config.any(other => {
        other.config == "firewall" && other.name == "eywrt_zone_\{name}"
      })
    Some({
      id,
      section: section.name,
      ports: port_modes(section, ports),
      network,
      address: interface.bind(address_of),
      managed,
    })
  })
  vlans.sort_by_key(vlan => vlan.id)
  Some({ bridge, ports, vlans, })
}

///|
/// The configuration wanted after a new isolated network on VLAN `id`:
/// the router at `address`, a DHCP pool, a firewall zone that may use the
/// router for DHCP and DNS and may reach the internet, but not the LAN.
/// The first VLAN also turns VLAN filtering on: the LAN moves to VLAN 1,
/// untagged on every port, so nothing changes for it.
pub fn create_vlan(
  config : Array[@uci.Section],
  id~ : @domain.VlanId,
  name~ : @domain.NetworkName,
  address~ : @domain.Cidr,
) -> Array[@uci.Section] raise VlanError {
  guard switch_of(config) is Some(sw) else { raise NoBridge }
  guard address.prefix is (16..<=24) else { raise PrefixOutOfRange(address) }
  guard address.address != address.network() &&
    address.address != address.broadcast() else {
    raise NotAHostAddress(address)
  }
  // Once filtering is on, VLAN 1 carries the LAN.
  guard !(sw.vlans.is_empty() && id.value == 1) &&
    !sw.vlans.any(vlan => vlan.id == id) else {
    raise IdTaken(id)
  }
  let network = "\{name}"
  let taken = config.any(section => {
    (section_is(section, "network", "interface") && section.name == network) ||
    (
      section_is(section, "firewall", "zone") &&
      text_of(section, "name") == Some(network)
    )
  })
  guard !taken else { raise NameTaken(name) }
  for section in config {
    if section_is(section, "network", "interface") &&
      address_of(section) is Some(other) &&
      other.overlaps(address) {
      raise AddressOverlaps(section.name)
    }
  }
  let base = if sw.vlans.is_empty() {
    enable_filtering(config, sw)
  } else {
    config
  }
  let added : Array[@uci.Section] = [
    {
      config: "network",
      name: vlan_section_name(id),
      kind: "bridge-vlan",
      options: { "device": Text(sw.bridge), "vlan": Text("\{id}") },
    },
    {
      config: "network",
      name: network,
      kind: "interface",
      options: {
        "device": Text("\{sw.bridge}.\{id}"),
        "proto": Text("static"),
        "ipaddr": Text("\{address.address}"),
        "netmask": Text("\{address.netmask()}"),
      },
    },
    {
      config: "dhcp",
      name: "eywrt_dhcp_\{network}",
      kind: "dhcp",
      options: {
        "interface": Text(network),
        "start": Text("100"),
        "limit": Text("150"),
        "leasetime": Text("12h"),
      },
    },
    {
      config: "firewall",
      name: "eywrt_zone_\{network}",
      kind: "zone",
      options: {
        "name": Text(network),
        "network": List([network]),
        "input": Text("REJECT"),
        "output": Text("ACCEPT"),
        "forward": Text("REJECT"),
      },
    },
    {
      config: "firewall",
      name: "eywrt_\{network}_dhcp",
      kind: "rule",
      options: {
        "name": Text("eywrt: \{network} DHCP"),
        "src": Text(network),
        "proto": Text("udp"),
        "dest_port": Text("67"),
        "target": Text("ACCEPT"),
      },
    },
    {
      config: "firewall",
      name: "eywrt_\{network}_dns",
      kind: "rule",
      options: {
        "name": Text("eywrt: \{network} DNS"),
        "src": Text(network),
        "proto": List(["tcp", "udp"]),
        "dest_port": Text("53"),
        "target": Text("ACCEPT"),
      },
    },
  ]
  let has_wan = config.any(section => {
    section_is(section, "firewall", "zone") &&
    text_of(section, "name") == Some("wan")
  })
  if has_wan {
    added.push({
      config: "firewall",
      name: "eywrt_fwd_\{network}",
      kind: "forwarding",
      options: { "src": Text(network), "dest": Text("wan") },
    })
  }
  [..base, ..added]
}

///|
/// The configuration wanted after VLAN `id` and everything eywrt created
/// for it are removed.
pub fn delete_vlan(
  config : Array[@uci.Section],
  id : @domain.VlanId,
) -> Array[@uci.Section] raise VlanError {
  guard switch_of(config) is Some(sw) else { raise NoBridge }
  guard sw.vlans.search_by(vlan => vlan.id == id) is Some(index) else {
    raise UnknownVlan(id)
  }
  let vlan = sw.vlans[index]
  guard vlan.managed && vlan.network is Some(network) else {
    raise NotManaged(id)
  }
  let removed = [("network", vlan.section), ..owned_sections(network)]
  config.filter(section => !removed.contains((section.config, section.name)))
}

///|
/// The configuration wanted after `port` carries VLAN `id` in `mode`.
/// Making a port untagged here makes it leave the VLAN it was untagged in.
pub fn set_port(
  config : Array[@uci.Section],
  id : @domain.VlanId,
  port : String,
  mode : PortMode,
) -> Array[@uci.Section] raise VlanError {
  guard switch_of(config) is Some(sw) else { raise NoBridge }
  guard sw.vlans.any(vlan => vlan.id == id) else { raise UnknownVlan(id) }
  guard sw.ports.contains(port) else { return config }
  config.map(section => {
    guard sw.vlans.search_by(vlan => {
        vlan.section == section.name && section.config == "network"
      })
      is Some(index) else {
      return section
    }
    let vlan = sw.vlans[index]
    let modes = vlan.ports.map(pair => {
      guard pair.0 == port else { return pair }
      if vlan.id == id {
        (port, mode)
      } else if mode is Untagged && pair.1 is Untagged {
        (port, Off)
      } else {
        pair
      }
    })
    guard modes != vlan.ports else { return section }
    let options = section.options.copy()
    let specs = port_specs(modes)
    if specs.is_empty() {
      options.remove("ports")
    } else {
      options["ports"] = List(specs)
    }
    { ..section, options, }
  })
}

///|
/// Turns VLAN filtering on without changing the LAN: VLAN 1 untagged on
/// every port, and every interface on the bare bridge moves to VLAN 1.
fn enable_filtering(
  config : Array[@uci.Section],
  sw : Switch,
) -> Array[@uci.Section] {
  let moved = config.map(section => {
    guard section_is(section, "network", "interface") &&
      text_of(section, "device") == Some(sw.bridge) else {
      return section
    }
    let options = section.options.copy()
    options["device"] = Text("\{sw.bridge}.1")
    { ..section, options, }
  })
  let lan_vlan : @uci.Section = {
    config: "network",
    name: "eywrt_vlan_1",
    kind: "bridge-vlan",
    options: {
      "device": Text(sw.bridge),
      "vlan": Text("1"),
      "ports": List(sw.ports.map(port => "\{port}:u*")),
    },
  }
  [..moved, lan_vlan]
}

///|
/// The interface whose subnet holds `ip`, if any.
pub fn network_of(config : Array[@uci.Section], ip : @domain.Ipv4) -> String? {
  let host = @domain.Cidr::parse("\{ip}/32") catch { _ => return None }
  for section in config {
    if section_is(section, "network", "interface") &&
      address_of(section) is Some(subnet) &&
      subnet.overlaps(host) {
      return Some(section.name)
    }
  }
  None
}
