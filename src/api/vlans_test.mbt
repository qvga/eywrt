///|
fn sec(
  config : String,
  name : String,
  kind : String,
  options : Map[String, @uci.Value],
) -> @uci.Section {
  { config, name, kind, options, }
}

///|
/// The parts of the dev container's configuration that VLANs touch.
let router : Array[@uci.Section] = [
  sec("network", "cfg030f15", "device", {
    "name": Text("br-lan"),
    "type": Text("bridge"),
    "ports": List(["lan1", "lan2", "lan3", "lan4"]),
  }),
  sec("network", "lan", "interface", {
    "device": Text("br-lan"),
    "proto": Text("static"),
    "ipaddr": Text("192.168.1.1"),
    "netmask": Text("255.255.255.0"),
  }),
  sec("network", "mgmt", "interface", {
    "device": Text("eth0"),
    "proto": Text("static"),
    "ipaddr": Text("172.31.88.2"),
    "netmask": Text("255.255.255.0"),
  }),
  sec("dhcp", "lan", "dhcp", { "interface": Text("lan") }),
  sec("firewall", "cfg02dc81", "zone", {
    "name": Text("lan"),
    "network": List(["lan", "mgmt"]),
  }),
  sec("firewall", "cfg03dc81", "zone", {
    "name": Text("wan"),
    "network": List(["wan", "wan6"]),
  }),
]

///|
fn vid(n : Int32) -> @domain.VlanId raise {
  @domain.VlanId::parse("\{n}")
}

///|
fn guest(config : Array[@uci.Section]) -> Array[@uci.Section] raise {
  @api.create_vlan(
    config,
    id=vid(20),
    name=@domain.NetworkName::parse("guest"),
    address=@domain.Cidr::parse("192.168.20.1/24"),
  )
}

///|
fn show_value(value : @uci.Value) -> String {
  match value {
    Text(text) => text
    List(items) => "[" + items.join(" ") + "]"
  }
}

///|
/// The operations a change sends to the router, one per line.
fn changes(before : Array[@uci.Section], after : Array[@uci.Section]) -> String {
  @uci.plan(before, after)
  .map(op => {
    match op {
      Add(s) => {
        let options = s.options
          .iter()
          .map(p => "\{p.0}=\{show_value(p.1)}")
          .to_array()
        "add \{s.config}.\{s.name} \{s.kind} \{options.join(" ")}"
      }
      Set(config~, section~, values~) => {
        let options = values
          .iter()
          .map(p => "\{p.0}=\{show_value(p.1)}")
          .to_array()
        "set \{config}.\{section} \{options.join(" ")}"
      }
      Unset(config~, section~, options~) =>
        "unset \{config}.\{section} \{options.join(" ")}"
      Delete(config~, section~) => "delete \{config}.\{section}"
    }
  })
  .join("\n")
}

///|
/// One line per VLAN: id, network, address, managed, port modes.
fn show_switch(config : Array[@uci.Section]) -> String {
  guard @api.switch_of(config) is Some(sw) else { return "no bridge" }
  let lines = ["\{sw.bridge}: \{sw.ports.join(" ")}"]
  for vlan in sw.vlans {
    let ports = vlan.ports
      .map(p => {
        let mode = match p.1 {
          Off => "-"
          Untagged => "u"
          Tagged => "t"
        }
        "\{p.0}:\{mode}"
      })
      .join(" ")
    let address = match vlan.address {
      Some(cidr) => "\{cidr}"
      None => "-"
    }
    let managed = if vlan.managed { "eywrt" } else { "other" }
    lines.push(
      "\{vlan.id} \{vlan.network.unwrap_or("-")} \{address} \{managed} \{ports}",
    )
  }
  lines.join("\n")
}

///|
test "bridge without vlan filtering has no vlans" {
  inspect(show_switch(router), content="br-lan: lan1 lan2 lan3 lan4")
  inspect(show_switch([]), content="no bridge")
}

///|
test "first vlan turns filtering on and moves the lan to vlan 1 unchanged" {
  inspect(
    changes(router, guest(router)),
    content=(
      #|set network.lan device=br-lan.1
      #|add network.eywrt_vlan_1 bridge-vlan device=br-lan vlan=1 ports=[lan1:u* lan2:u* lan3:u* lan4:u*]
      #|add network.eywrt_vlan_20 bridge-vlan device=br-lan vlan=20
      #|add network.guest interface device=br-lan.20 proto=static ipaddr=192.168.20.1 netmask=255.255.255.0
      #|add dhcp.eywrt_dhcp_guest dhcp interface=guest start=100 limit=150 leasetime=12h
      #|add firewall.eywrt_zone_guest zone name=guest network=[guest] input=REJECT output=ACCEPT forward=REJECT
      #|add firewall.eywrt_guest_dhcp rule name=eywrt: guest DHCP src=guest proto=udp dest_port=67 target=ACCEPT
      #|add firewall.eywrt_guest_dns rule name=eywrt: guest DNS src=guest proto=[tcp udp] dest_port=53 target=ACCEPT
      #|add firewall.eywrt_fwd_guest forwarding src=guest dest=wan
    ),
  )
}

///|
test "vlans are read back with their network, ports and owner" {
  let with_guest = guest(router)
  inspect(
    show_switch(with_guest),
    content=(
      #|br-lan: lan1 lan2 lan3 lan4
      #|1 lan 192.168.1.1/24 other lan1:u lan2:u lan3:u lan4:u
      #|20 guest 192.168.20.1/24 eywrt lan1:- lan2:- lan3:- lan4:-
    ),
  )
}

///|
test "second vlan adds only its own sections" {
  let with_guest = guest(router)
  let with_iot = @api.create_vlan(
    with_guest,
    id=vid(30),
    name=@domain.NetworkName::parse("iot"),
    address=@domain.Cidr::parse("10.30.0.1/16"),
  )
  inspect(
    changes(with_guest, with_iot),
    content=(
      #|add network.eywrt_vlan_30 bridge-vlan device=br-lan vlan=30
      #|add network.iot interface device=br-lan.30 proto=static ipaddr=10.30.0.1 netmask=255.255.0.0
      #|add dhcp.eywrt_dhcp_iot dhcp interface=iot start=100 limit=150 leasetime=12h
      #|add firewall.eywrt_zone_iot zone name=iot network=[iot] input=REJECT output=ACCEPT forward=REJECT
      #|add firewall.eywrt_iot_dhcp rule name=eywrt: iot DHCP src=iot proto=udp dest_port=67 target=ACCEPT
      #|add firewall.eywrt_iot_dns rule name=eywrt: iot DNS src=iot proto=[tcp udp] dest_port=53 target=ACCEPT
      #|add firewall.eywrt_fwd_iot forwarding src=iot dest=wan
    ),
  )
}

///|
test "creating a vlan is refused when it would clash" {
  let with_guest = guest(router)
  let name = @domain.NetworkName::parse("lab")
  let cases : Array[(@domain.VlanId, String, String, @api.VlanError)] = [
    (vid(20), "lab", "10.9.0.1/24", IdTaken(vid(20))),
    // VLAN 1 carries the LAN once filtering is on.
    (vid(1), "lab", "10.9.0.1/24", IdTaken(vid(1))),
    (
      vid(40),
      "guest",
      "10.9.0.1/24",
      NameTaken(@domain.NetworkName::parse("guest")),
    ),
    // Zone names count too: "wan" is a zone but not an interface here.
    (
      vid(40),
      "wan",
      "10.9.0.1/24",
      NameTaken(@domain.NetworkName::parse("wan")),
    ),
    (vid(40), "lab", "192.168.20.9/24", AddressOverlaps("guest")),
    (vid(40), "lab", "192.168.0.1/16", AddressOverlaps("lan")),
    (
      vid(40),
      "lab",
      "10.9.0.0/24",
      NotAHostAddress(@domain.Cidr::parse("10.9.0.0/24")),
    ),
    (
      vid(40),
      "lab",
      "10.9.0.255/24",
      NotAHostAddress(@domain.Cidr::parse("10.9.0.255/24")),
    ),
    (
      vid(40),
      "lab",
      "10.9.0.1/25",
      PrefixOutOfRange(@domain.Cidr::parse("10.9.0.1/25")),
    ),
    (
      vid(40),
      "lab",
      "10.9.0.1/15",
      PrefixOutOfRange(@domain.Cidr::parse("10.9.0.1/15")),
    ),
  ]
  for case in cases {
    let (id, name_text, address, expected) = case
    let name = @domain.NetworkName::parse(name_text)
    let address = @domain.Cidr::parse(address)
    assert_eq(
      refused(() => @api.create_vlan(with_guest, id~, name~, address~)),
      expected,
    )
  }
  let address = @domain.Cidr::parse("10.9.0.1/24")
  let twenty = vid(20)
  assert_eq(
    refused(() => @api.create_vlan([], id=twenty, name~, address~)),
    NoBridge,
  )
}

///|
test "making a port untagged moves it out of its old untagged vlan" {
  let with_guest = guest(router)
  let after = @api.set_port(with_guest, vid(20), "lan4", Untagged)
  inspect(
    changes(with_guest, after),
    content=(
      #|set network.eywrt_vlan_1 ports=[lan1:u* lan2:u* lan3:u*]
      #|set network.eywrt_vlan_20 ports=[lan4:u*]
    ),
  )
}

///|
test "a port can be tagged in several vlans and removed again" {
  let with_guest = guest(router)
  let tagged = @api.set_port(with_guest, vid(20), "lan1", Tagged)
  inspect(
    show_switch(tagged),
    content=(
      #|br-lan: lan1 lan2 lan3 lan4
      #|1 lan 192.168.1.1/24 other lan1:u lan2:u lan3:u lan4:u
      #|20 guest 192.168.20.1/24 eywrt lan1:t lan2:- lan3:- lan4:-
    ),
  )
  let off = @api.set_port(tagged, vid(20), "lan1", Off)
  // The last port leaves: the option goes, so no empty list is written.
  inspect(changes(tagged, off), content="unset network.eywrt_vlan_20 ports")
}

///|
test "port specs without flags or with only a pvid flag are read like netifd" {
  let config = [
    ..router,
    sec("network", "v5", "bridge-vlan", {
      "device": Text("br-lan"),
      "vlan": Text("5"),
      "ports": Text("lan1 lan2:t lan3:u lan4:*"),
    }),
  ]
  inspect(
    show_switch(config),
    content=(
      #|br-lan: lan1 lan2 lan3 lan4
      #|5 - - other lan1:t lan2:t lan3:u lan4:t
    ),
  )
}

///|
test "setting a port on an unknown vlan or port is refused" {
  let with_guest = guest(router)
  let unknown = vid(99)
  assert_eq(
    refused(() => @api.set_port(with_guest, unknown, "lan1", Tagged)),
    UnknownVlan(unknown),
  )
  // An unknown port changes nothing.
  assert_eq(@api.set_port(with_guest, vid(20), "wan", Tagged), with_guest)
}

///|
test "deleting a vlan removes everything eywrt made for it and nothing else" {
  let with_guest = @api.set_port(guest(router), vid(20), "lan4", Untagged)
  let after = @api.delete_vlan(with_guest, vid(20))
  inspect(
    changes(with_guest, after),
    content=(
      #|delete network.eywrt_vlan_20
      #|delete network.guest
      #|delete dhcp.eywrt_dhcp_guest
      #|delete firewall.eywrt_zone_guest
      #|delete firewall.eywrt_guest_dhcp
      #|delete firewall.eywrt_guest_dns
      #|delete firewall.eywrt_fwd_guest
    ),
  )
}

///|
test "vlans eywrt did not create cannot be deleted" {
  let with_guest = guest(router)
  let lan_vlan = vid(1)
  assert_eq(
    refused(() => @api.delete_vlan(with_guest, lan_vlan)),
    NotManaged(lan_vlan),
  )
  let missing = vid(77)
  assert_eq(
    refused(() => @api.delete_vlan(with_guest, missing)),
    UnknownVlan(missing),
  )
}

///|
test "creating then deleting a vlan plans nothing a second time" {
  let once = guest(router)
  assert_eq(changes(once, guest(once |> @api.delete_vlan(vid(20)))), "")
}

///|
/// Runs a VLAN change that is expected to be refused and returns why.
fn refused(
  change : () -> Array[@uci.Section] raise @api.VlanError,
) -> @api.VlanError raise {
  try change() catch {
    err => err
  } noraise {
    _ => fail("expected the change to be refused")
  }
}

///|
test "an address belongs to the network whose subnet holds it" {
  let config = guest(router)
  let ip = (text : String) => @domain.Ipv4::parse(text)
  assert_eq(@api.network_of(config, ip("192.168.1.148")), Some("lan"))
  assert_eq(@api.network_of(config, ip("192.168.20.148")), Some("guest"))
  assert_eq(@api.network_of(config, ip("10.0.0.1")), None)
}
