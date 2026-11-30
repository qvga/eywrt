///|
/// A client that holds a DHCP lease from the router.
#derive(Eq, Debug)
pub struct Device {
  mac : @domain.Mac
  ipv4 : @domain.Ipv4
  /// The hostname the client sent, or else a name the router knows for it.
  name : String?
  /// Seconds until the lease ends; `None` when it does not expire.
  expires_in : Int32?
}

///|
/// One request for everything the device list needs: leases and host hints.
pub fn devices_request(session : @ubus.SessionId) -> Json {
  @ubus.batch([
    @ubus.call(session, "luci-rpc", "getDHCPLeases", {}),
    @ubus.call(session, "luci-rpc", "getHostHints", {}),
  ])
}

///|
/// The devices in a reply to `devices_request`, ordered by IPv4 address.
/// Lease entries with an unreadable MAC or address are left out.
pub fn parse_devices(text : StringView) -> Array[Device] raise @ubus.UbusError {
  guard @ubus.parse_batch(text, count=2) is [leases, hints] else {
    raise @ubus.Malformed("devices reply does not have two parts")
  }
  guard leases is { "dhcp_leases": Array(entries), .. } else {
    raise @ubus.Malformed("leases reply has no dhcp_leases list")
  }
  let names = hint_names(hints)
  let devices = entries.filter_map(entry => device_of(entry, names))
  devices.sort_by_key(device => device.ipv4)
  devices
}

///|
/// Names from host hints, by MAC. Hints are keyed by upper-case MAC.
fn hint_names(hints : Json) -> Map[@domain.Mac, String] {
  let names = Map([])
  guard hints is Object(entries) else { return names }
  for key, hint in entries {
    guard hint is { "name": String(name), .. } else { continue }
    let mac = @domain.Mac::parse(key) catch { _ => continue }
    names[mac] = name
  }
  names
}

///|
fn device_of(entry : Json, names : Map[@domain.Mac, String]) -> Device? {
  guard entry is { "macaddr": String(mac_text), "ipaddr": String(ip_text), .. } else {
    return None
  }
  let mac = @domain.Mac::parse(mac_text) catch { _ => return None }
  let ipv4 = @domain.Ipv4::parse(ip_text) catch { _ => return None }
  let name = match entry {
    { "hostname": String(hostname), .. } => Some(hostname)
    _ => names.get(mac)
  }
  let expires_in = match entry {
    { "expires": Number(seconds, ..), .. } => Some(seconds.to_int())
    _ => None
  }
  Some({ mac, ipv4, name, expires_in, })
}
