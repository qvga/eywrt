///|
/// A fixed IPv4 address for one or more MAC addresses (a `host` section in
/// the `dhcp` config that has both).
#derive(Eq, Debug)
pub struct Reservation {
  /// The name of the UCI section, needed to remove the reservation.
  section : String
  macs : Array[@domain.Mac]
  ipv4 : @domain.Ipv4
  /// The hostname the router gives the device, if the section sets one.
  name : String?
}

///|
/// The request body that reads all `host` sections.
pub fn hosts_request(session : @ubus.SessionId) -> Json {
  @uci.get_request(session, config="dhcp", kind="host")
}

///|
/// The `host` sections in a reply to `hosts_request`.
pub fn parse_hosts(
  text : StringView,
) -> Array[@uci.Section] raise @ubus.UbusError {
  @uci.parse_sections(config="dhcp", @ubus.parse_reply(text))
}

///|
/// The reservation that covers `mac`, if a host section has one.
pub fn reservation_for(
  hosts : Array[@uci.Section],
  mac : @domain.Mac,
) -> Reservation? {
  for section in hosts {
    if reservation_of(section) is Some(reservation) &&
      reservation.macs.contains(mac) {
      return Some(reservation)
    }
  }
  None
}

///|
/// A host section is a reservation when it has an address and a MAC.
/// Other host sections exist: name-only entries, or `ip 'ignore'`.
fn reservation_of(section : @uci.Section) -> Reservation? {
  guard section.options.get("ip") is Some(Text(ip_text)) else { return None }
  let ipv4 = @domain.Ipv4::parse(ip_text) catch { _ => return None }
  // dnsmasq accepts several MACs: as a list, or space-separated in one string.
  let mac_texts = match section.options.get("mac") {
    Some(Text(text)) => text.split(" ").map(part => part.to_owned()).to_array()
    Some(List(items)) => items
    None => []
  }
  let macs = mac_texts.filter_map(text => {
    Some(@domain.Mac::parse(text)) catch {
      _ => None
    }
  })
  guard !macs.is_empty() else { return None }
  let name = match section.options.get("name") {
    Some(Text(name)) => Some(name)
    _ => None
  }
  Some({ section: section.name, macs, ipv4, name, })
}

///|
/// The host sections wanted when `device` keeps its current address. The
/// section name comes from the MAC, so reserving twice gives the same result.
pub fn reserve(
  hosts : Array[@uci.Section],
  device : Device,
) -> Array[@uci.Section] {
  let name = "eywrt_host_\{device.mac.compact()}"
  let managed : Map[String, @uci.Value] = {
    "mac": Text("\{device.mac}"),
    "ip": Text("\{device.ipv4}"),
  }
  // dnsmasq needs a valid hostname; a display name such as "Bob's phone" is not one.
  if device.name is Some(text) && is_hostname(text) {
    managed["name"] = Text(text)
  }
  guard hosts.any(section => section.name == name) else {
    return [..hosts, { config: "dhcp", name, kind: "host", options: managed, }]
  }
  // Options this program does not manage stay as they are.
  hosts.map(section => {
    guard section.name == name else { return section }
    let options = section.options.copy()
    for key, value in managed {
      options[key] = value
    }
    { ..section, options, }
  })
}

///|
/// The host sections wanted when the reservation in `section` is removed.
pub fn unreserve(
  hosts : Array[@uci.Section],
  section : String,
) -> Array[@uci.Section] {
  hosts.filter(host => host.name != section)
}

///|
fn is_hostname(text : String) -> Bool {
  try @domain.Hostname::parse(text) catch {
    _ => false
  } noraise {
    _ => true
  }
}

///|
/// The reservations none of whose MACs has a lease now. These devices are
/// not in the device list, but their reservations still exist.
pub fn offline_reservations(
  hosts : Array[@uci.Section],
  devices : Array[Device],
) -> Array[Reservation] {
  hosts
  .filter_map(reservation_of)
  .filter(reservation => {
    !devices.any(device => reservation.macs.contains(device.mac))
  })
}
