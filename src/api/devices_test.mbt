///|
/// One line per device: address, MAC, name and lease time.
fn render(devices : Array[@api.Device]) -> String {
  devices
  .map(d => {
    let name = d.name.unwrap_or("-")
    let expires = match d.expires_in {
      Some(seconds) => "\{seconds}s"
      None => "never"
    }
    "\{d.ipv4} \{d.mac} \{name} \{expires}"
  })
  .join("\n")
}

///|
/// A batch reply with the given leases and hints data.
fn reply(leases : Json, hints : Json) -> String {
  Json::array([
    { "jsonrpc": "2.0", "id": 1, "result": [0, leases] },
    { "jsonrpc": "2.0", "id": 2, "result": [0, hints] },
  ]).stringify()
}

///|
test "devices request asks for leases and host hints in one batch" {
  let session = @ubus.parse_login(
    (
      #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa"}]}
    ),
  )
  json_inspect(@api.devices_request(session), content=[
    {
      "jsonrpc": "2.0",
      "id": 1,
      "method": "call",
      "params": [
        "5f2dd1e9f6941a431275459678af32aa",
        "luci-rpc",
        "getDHCPLeases",
        {},
      ],
    },
    {
      "jsonrpc": "2.0",
      "id": 2,
      "method": "call",
      "params": [
        "5f2dd1e9f6941a431275459678af32aa",
        "luci-rpc",
        "getHostHints",
        {},
      ],
    },
  ])
}

///|
test "every lease is a device, ordered by address" {
  // Recorded from the dev container with four fake clients. Host hints also
  // list the router's own interfaces; those have no lease and are not devices.
  let leases : Json = {
    "dhcp_leases": [
      {
        "expires": 43196,
        "macaddr": "02:E4:00:00:00:04",
        "duid": "0102e400000004",
        "ipaddr": "192.168.1.148",
      },
      {
        "expires": 43192,
        "hostname": "living-room-tv",
        "macaddr": "02:E4:00:00:00:03",
        "ipaddr": "192.168.1.147",
      },
      {
        "expires": 43188,
        "hostname": "printer",
        "macaddr": "02:E4:00:00:00:02",
        "ipaddr": "192.168.1.146",
      },
      {
        "expires": 43184,
        "hostname": "laptop",
        "macaddr": "02:E4:00:00:00:01",
        "ipaddr": "192.168.1.10",
      },
    ],
    "dhcp6_leases": [],
  }
  let hints : Json = {
    "02:E4:00:00:00:01": { "ipaddrs": ["192.168.1.10"], "name": "laptop" },
    "02:E4:00:00:00:04": { "ipaddrs": ["192.168.1.148"] },
    "22:18:9C:D0:23:F3": { "ipaddrs": ["172.31.88.2"], "name": "eywrt-openwrt" },
  }
  inspect(
    render(@api.parse_devices(reply(leases, hints))),
    content=(
      #|192.168.1.10 02:e4:00:00:00:01 laptop 43184s
      #|192.168.1.146 02:e4:00:00:00:02 printer 43188s
      #|192.168.1.147 02:e4:00:00:00:03 living-room-tv 43192s
      #|192.168.1.148 02:e4:00:00:00:04 - 43196s
    ),
  )
}

///|
test "lease without hostname takes the name the router knows" {
  let leases : Json = {
    "dhcp_leases": [
      {
        "expires": 100,
        "macaddr": "02:E4:00:00:00:04",
        "ipaddr": "192.168.1.148",
      },
      {
        "expires": 100,
        "hostname": "own-name",
        "macaddr": "02:E4:00:00:00:05",
        "ipaddr": "192.168.1.149",
      },
    ],
  }
  let hints : Json = {
    "02:E4:00:00:00:04": { "name": "phone" },
    "02:E4:00:00:00:05": { "name": "hint-name" },
  }
  inspect(
    render(@api.parse_devices(reply(leases, hints))),
    content=(
      #|192.168.1.148 02:e4:00:00:00:04 phone 100s
      #|192.168.1.149 02:e4:00:00:00:05 own-name 100s
    ),
  )
}

///|
test "lease that does not expire has no lease time" {
  let leases : Json = {
    "dhcp_leases": [
      {
        "expires": false,
        "macaddr": "02:E4:00:00:00:01",
        "ipaddr": "192.168.1.2",
      },
    ],
  }
  inspect(
    render(@api.parse_devices(reply(leases, {}))),
    content="192.168.1.2 02:e4:00:00:00:01 - never",
  )
}

///|
test "unreadable lease entries are left out" {
  let leases : Json = {
    "dhcp_leases": [
      { "expires": 1, "macaddr": "not-a-mac", "ipaddr": "192.168.1.2" },
      {
        "expires": 1,
        "macaddr": "02:E4:00:00:00:02",
        "ipaddr": "192.168.1.300",
      },
      { "expires": 1, "macaddr": "02:E4:00:00:00:03" },
      { "expires": 1, "macaddr": "02:E4:00:00:00:04", "ipaddr": "192.168.1.4" },
    ],
  }
  inspect(
    render(@api.parse_devices(reply(leases, { "bad-mac": { "name": "x" } }))),
    content="192.168.1.4 02:e4:00:00:00:04 - 1s",
  )
}

///|
test "leases reply without a lease list is malformed" {
  try @api.parse_devices(reply({}, {})) catch {
    err => assert_true(err is @ubus.Malformed(_))
  } noraise {
    _ => fail("expected a malformed reply")
  }
}
