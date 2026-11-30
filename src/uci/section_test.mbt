///|
test "get request reads one section type of a config" {
  json_inspect(params(@uci.get_request(session, config="dhcp", kind="host")), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "get",
    { "config": "dhcp", "type": "host" },
  ])
}

///|
test "sections come back in file order with text and list options" {
  // Shape recorded from the container; `.index` is the position in the file.
  let data : Json = {
    "values": {
      "second": {
        ".anonymous": false,
        ".type": "host",
        ".name": "second",
        ".index": 7,
        "mac": ["02:e4:00:00:00:02", "02:e4:00:00:00:03"],
        "ip": "192.168.1.51",
      },
      "cfg04fe63": {
        ".anonymous": true,
        ".type": "host",
        ".name": "cfg04fe63",
        ".index": 4,
        "mac": "02:e4:00:00:00:01",
        "ip": "192.168.1.50",
        "name": "laptop",
      },
    },
  }
  assert_eq(@uci.parse_sections(config="dhcp", data), [
    host("cfg04fe63", {
      "mac": "02:e4:00:00:00:01",
      "ip": "192.168.1.50",
      "name": "laptop",
    }),
    {
      config: "dhcp",
      name: "second",
      kind: "host",
      options: {
        "mac": List(["02:e4:00:00:00:02", "02:e4:00:00:00:03"]),
        "ip": Text("192.168.1.51"),
      },
    },
  ])
}

///|
test "config without matching sections gives no sections" {
  assert_eq(@uci.parse_sections(config="dhcp", { "values": {} }), [])
}

///|
test "unreadable section data is malformed" {
  let cases : Array[Json] = [
    {},
    { "values": [] },
    { "values": { "a": { ".name": "a", ".index": 1 } } },
    {
      "values": { "a": { ".type": "host", ".name": "a", ".index": 1, "ip": 5 } },
    },
    {
      "values": {
        "a": { ".type": "host", ".name": "a", ".index": 1, "mac": [1] },
      },
    },
  ]
  for data in cases {
    try @uci.parse_sections(config="dhcp", data) catch {
      err => assert_true(err is @ubus.Malformed(_))
    } noraise {
      _ => fail("expected malformed: \{data.stringify()}")
    }
  }
}
