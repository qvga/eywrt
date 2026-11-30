///|
test "config request reads dhcp, firewall and network whole" {
  let session = @ubus.parse_login(
    (
      #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa"}]}
    ),
  )
  guard @api.config_request(session) is Array(calls) else {
    fail("not a batch")
  }
  json_inspect(
    calls.map(call => {
      guard call is { "params": params, .. } else { panic() }
      params
    }),
    content=[
      // Staged changes are dropped first, so the reads show what the router
      // has: rpcd puts a rolled-back apply's changes back into the session.
      [
        "5f2dd1e9f6941a431275459678af32aa",
        "uci",
        "revert",
        { "config": "dhcp" },
      ],
      [
        "5f2dd1e9f6941a431275459678af32aa",
        "uci",
        "revert",
        { "config": "firewall" },
      ],
      [
        "5f2dd1e9f6941a431275459678af32aa",
        "uci",
        "revert",
        { "config": "network" },
      ],
      ["5f2dd1e9f6941a431275459678af32aa", "uci", "get", { "config": "dhcp" }],
      [
        "5f2dd1e9f6941a431275459678af32aa",
        "uci",
        "get",
        { "config": "firewall" },
      ],
      [
        "5f2dd1e9f6941a431275459678af32aa",
        "uci",
        "get",
        { "config": "network" },
      ],
    ],
  )
}

///|
test "config reply gives the sections of each config with their config name" {
  // Shapes recorded from the container (shortened).
  let reply =
    #|[{"jsonrpc":"2.0","id":1,"result":[0]},{"jsonrpc":"2.0","id":2,"result":[0]},{"jsonrpc":"2.0","id":3,"result":[0]},
    #| {"jsonrpc":"2.0","id":4,"result":[0,{"values":{"eywrt_host_02e400000001":{".anonymous":false,".type":"host",".name":"eywrt_host_02e400000001",".index":4,"mac":"02:e4:00:00:00:01","ip":"192.168.1.50"}}}]},
    #| {"jsonrpc":"2.0","id":5,"result":[0,{"values":{"cfg02dc81":{".anonymous":true,".type":"zone",".name":"cfg02dc81",".index":1,"name":"lan","network":["lan"]}}}]},
    #| {"jsonrpc":"2.0","id":6,"result":[0,{"values":{"lan":{".anonymous":false,".type":"interface",".name":"lan",".index":3,"device":"br-lan","proto":"static"}}}]}]
  let sections = @api.parse_config(reply)
  inspect(
    sections.map(s => "\{s.config}.\{s.name}=\{s.kind}").join("\n"),
    content=(
      #|dhcp.eywrt_host_02e400000001=host
      #|firewall.cfg02dc81=zone
      #|network.lan=interface
    ),
  )
  assert_eq(sections[1].options.get("network"), Some(List(["lan"])))
}
