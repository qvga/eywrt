///|
/// A device as the router would report it.
fn device(mac : String, ip : String, name? : String) -> @api.Device raise {
  let lease : Map[String, Json] = {
    "expires": 100,
    "macaddr": Json::string(mac),
    "ipaddr": Json::string(ip),
  }
  if name is Some(name) {
    lease["hostname"] = Json::string(name)
  }
  let devices = @api.parse_devices(
    reply({ "dhcp_leases": [Json::object(lease)] }, {}),
  )
  devices[0]
}

///|
fn host_section(
  name : String,
  options : Map[String, @uci.Value],
) -> @uci.Section {
  { config: "dhcp", name, kind: "host", options, }
}

///|
/// "section: ip for mac, mac" or "none".
fn show(reservation : @api.Reservation?) -> String {
  match reservation {
    None => "none"
    Some(r) => {
      let macs = r.macs.map(mac => "\{mac}").join(", ")
      "\{r.section}: \{r.ipv4} for \{macs}"
    }
  }
}

///|
test "hosts request reads the host sections of dhcp" {
  let session = @ubus.parse_login(
    (
      #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa"}]}
    ),
  )
  guard @api.hosts_request(session) is { "params": params, .. } else {
    fail("not a call")
  }
  json_inspect(params, content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "get",
    { "config": "dhcp", "type": "host" },
  ])
}

///|
test "hosts reply gives the host sections" {
  // Recorded from the container after one reservation was applied.
  let reply =
    #|{"jsonrpc":"2.0","id":1,"result":[0,{"values":{"eywrt_host_02e400000001":{".anonymous":false,".type":"host",".name":"eywrt_host_02e400000001",".index":4,"mac":"02:e4:00:00:00:01","ip":"192.168.1.50","name":"laptop"}}}]}
  assert_eq(@api.parse_hosts(reply), [
    host_section("eywrt_host_02e400000001", {
      "mac": Text("02:e4:00:00:00:01"),
      "ip": Text("192.168.1.50"),
      "name": Text("laptop"),
    }),
  ])
}

///|
test "reservation is found by mac in any notation" {
  let mac = @domain.Mac::parse("02:e4:00:00:00:01")
  let cases : Array[@uci.Value] = [
    Text("02:E4:00:00:00:01"),
    Text("02-e4-00-00-00-01"),
    // dnsmasq allows several MACs for one address, as a list or in one string.
    List(["02:e4:00:00:00:09", "02:e4:00:00:00:01"]),
    Text("02:e4:00:00:00:09 02:e4:00:00:00:01"),
  ]
  for value in cases {
    let hosts = [
      host_section("cfg1", { "mac": value, "ip": Text("192.168.1.50") }),
    ]
    assert_true(@api.reservation_for(hosts, mac) is Some(_))
  }
  inspect(
    show(
      @api.reservation_for(
        [
          host_section("other", {
            "mac": Text("02:e4:00:00:00:07"),
            "ip": Text("192.168.1.70"),
          }),
          host_section("cfg1", { "mac": cases[2], "ip": Text("192.168.1.50") }),
        ],
        mac,
      ),
    ),
    content="cfg1: 192.168.1.50 for 02:e4:00:00:00:09, 02:e4:00:00:00:01",
  )
}

///|
test "host section without a fixed address is not a reservation" {
  let mac = @domain.Mac::parse("02:e4:00:00:00:01")
  let cases : Array[Map[String, @uci.Value]] = [
    {},
    { "mac": Text("02:e4:00:00:00:01") },
    // `ignore` tells dnsmasq not to serve this client at all.
    { "mac": Text("02:e4:00:00:00:01"), "ip": Text("ignore") },
    { "mac": Text("02:e4:00:00:00:02"), "ip": Text("192.168.1.50") },
    { "mac": Text("not-a-mac"), "ip": Text("192.168.1.50") },
    { "ip": Text("192.168.1.50") },
  ]
  for options in cases {
    inspect(
      show(@api.reservation_for([host_section("cfg1", options)], mac)),
      content="none",
    )
  }
}

///|
test "reserve pins the current address under a name made from the mac" {
  let laptop = device("02:E4:00:00:00:01", "192.168.1.145", name="laptop")
  let existing = host_section("cfg1", {
    "mac": Text("02:e4:00:00:00:07"),
    "ip": Text("192.168.1.70"),
  })
  assert_eq(@api.reserve([existing], laptop), [
    existing,
    host_section("eywrt_host_02e400000001", {
      "mac": Text("02:e4:00:00:00:01"),
      "ip": Text("192.168.1.145"),
      "name": Text("laptop"),
    }),
  ])
}

///|
test "reserve leaves out a name that is not a hostname" {
  let expected = [
    host_section("eywrt_host_02e400000001", {
      "mac": Text("02:e4:00:00:00:01"),
      "ip": Text("192.168.1.145"),
    }),
  ]
  assert_eq(
    @api.reserve([], device("02:e4:00:00:00:01", "192.168.1.145")),
    expected,
  )
  assert_eq(
    @api.reserve(
      [],
      device("02:e4:00:00:00:01", "192.168.1.145", name="Jakob's phone"),
    ),
    expected,
  )
}

///|
test "reserving twice changes nothing the second time" {
  let laptop = device("02:e4:00:00:00:01", "192.168.1.145", name="laptop")
  let once = @api.reserve([], laptop)
  assert_eq(@api.reserve(once, laptop), once)
  assert_eq(@uci.plan(once, @api.reserve(once, laptop)), [])
}

///|
test "reserve replaces an older eywrt reservation of the same device" {
  let moved = device("02:e4:00:00:00:01", "192.168.1.200", name="laptop")
  let before = @api.reserve(
    [],
    device("02:e4:00:00:00:01", "192.168.1.145", name="laptop"),
  )
  assert_eq(@uci.plan(before, @api.reserve(before, moved)), [
    Set(config="dhcp", section="eywrt_host_02e400000001", values={
      "ip": Text("192.168.1.200"),
    }),
  ])
}

///|
test "unreserve removes only the named section" {
  let a = host_section("a", {
    "mac": Text("02:e4:00:00:00:01"),
    "ip": Text("192.168.1.50"),
  })
  let b = host_section("b", {
    "mac": Text("02:e4:00:00:00:02"),
    "ip": Text("192.168.1.51"),
  })
  assert_eq(@api.unreserve([a, b], "a"), [b])
  assert_eq(@api.unreserve([a, b], "missing"), [a, b])
}

///|
test "reserve keeps options it does not manage" {
  // For example a lease time somebody set in LuCI on the same section.
  let before = [
    host_section("eywrt_host_02e400000001", {
      "mac": Text("02:e4:00:00:00:01"),
      "ip": Text("192.168.1.145"),
      "leasetime": Text("12h"),
    }),
  ]
  let laptop = device("02:e4:00:00:00:01", "192.168.1.145")
  assert_eq(@api.reserve(before, laptop), before)
}

///|
test "reservations of devices without a lease are listed as offline" {
  let hosts = [
    host_section("online", {
      "mac": Text("02:e4:00:00:00:01"),
      "ip": Text("192.168.1.50"),
    }),
    host_section("offline", {
      "mac": Text("02:e4:00:00:00:02"),
      "ip": Text("192.168.1.51"),
      "name": Text("nas"),
    }),
    // One of its two MACs is connected, so the reservation is in use.
    host_section("dock", {
      "mac": List(["02:e4:00:00:00:03", "02:e4:00:00:00:04"]),
      "ip": Text("192.168.1.52"),
    }),
    host_section("not-a-reservation", { "name": Text("x") }),
  ]
  let devices = [
    device("02:e4:00:00:00:01", "192.168.1.50"),
    device("02:e4:00:00:00:04", "192.168.1.52"),
  ]
  let offline = @api.offline_reservations(hosts, devices)
  inspect(
    offline.map(r => show(Some(r))).join("\n"),
    content="offline: 192.168.1.51 for 02:e4:00:00:00:02",
  )
  assert_eq(offline[0].name, Some("nas"))
  assert_eq(@api.offline_reservations(hosts, []).length(), 3)
}

///|
test "host section with an address but no readable mac is not a reservation" {
  let hosts = [
    host_section("no-mac", { "ip": Text("192.168.1.53") }),
    host_section("bad-mac", { "mac": Text("zz"), "ip": Text("192.168.1.54") }),
  ]
  assert_eq(@api.offline_reservations(hosts, []), [])
}

///|
test "reserve changes only the section of that device" {
  let other = host_section("cfg1", {
    "mac": Text("02:e4:00:00:00:07"),
    "ip": Text("192.168.1.70"),
  })
  let before = @api.reserve(
    [other],
    device("02:e4:00:00:00:01", "192.168.1.145"),
  )
  let after = @api.reserve(before, device("02:e4:00:00:00:01", "192.168.1.200"))
  assert_eq(after[0], other)
  assert_eq(@uci.plan(before, after), [
    Set(config="dhcp", section="eywrt_host_02e400000001", values={
      "ip": Text("192.168.1.200"),
    }),
  ])
}
