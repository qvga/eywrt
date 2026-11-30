///|
test "add stages a named section with its options" {
  let section : @uci.Section = {
    config: "network",
    name: "eywrt_vlan_20",
    kind: "bridge-vlan",
    options: { "vlan": Text("20"), "ports": List(["lan1:u*", "lan2:t"]) },
  }
  json_inspect(params(@uci.Add(section).request(session)), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "add",
    {
      "config": "network",
      "type": "bridge-vlan",
      "name": "eywrt_vlan_20",
      "values": { "vlan": "20", "ports": ["lan1:u*", "lan2:t"] },
    },
  ])
}

///|
test "set, unset and delete name the section they change" {
  let set : @uci.Op = Set(config="dhcp", section="s1", values={
    "ip": Text("192.168.1.51"),
  })
  json_inspect(params(set.request(session)), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "set",
    { "config": "dhcp", "section": "s1", "values": { "ip": "192.168.1.51" } },
  ])
  let unset : @uci.Op = Unset(config="dhcp", section="s1", options=[
    "name", "dns",
  ])
  json_inspect(params(unset.request(session)), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "delete",
    { "config": "dhcp", "section": "s1", "options": ["name", "dns"] },
  ])
  let delete : @uci.Op = Delete(config="dhcp", section="s1")
  json_inspect(params(delete.request(session)), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "delete",
    { "config": "dhcp", "section": "s1" },
  ])
}

///|
test "every operation knows its config" {
  let ops : Array[@uci.Op] = [
    Add(laptop),
    Set(config="firewall", section="s", values={}),
    Unset(config="network", section="s", options=[]),
    Delete(config="wireless", section="s"),
  ]
  assert_eq(ops.map(op => op.config()), [
    "dhcp", "firewall", "network", "wireless",
  ])
}

///|
test "apply asks for rollback with the given timeout" {
  json_inspect(params(@uci.apply_request(session, timeout=30)), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "apply",
    { "rollback": true, "timeout": 30 },
  ])
}

///|
test "confirm and revert requests" {
  json_inspect(params(@uci.confirm_request(session)), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "confirm",
    {},
  ])
  json_inspect(params(@uci.revert_request(session, config="dhcp")), content=[
    "5f2dd1e9f6941a431275459678af32aa",
    "uci",
    "revert",
    { "config": "dhcp" },
  ])
}
