///|
test "board reply gives hostname, model and release" {
  // `system board` data from the OpenWrt 24.10.8 dev container.
  let data : Json = {
    "kernel": "7.0.0-44-generic",
    "hostname": "8bd4da0c5599",
    "system": "13th Gen Intel(R) Core(TM) i5-13600K",
    "model": "Gigabyte Technology Co., Ltd. B760M AORUS ELITE AX",
    "board_name": "gigabyte-technology-co-ltd-b760m-aorus-elite-ax",
    "release": {
      "distribution": "OpenWrt",
      "version": "24.10.8",
      "revision": "r29233-443ec4032a",
      "target": "x86/64",
      "description": "OpenWrt 24.10.8 r29233-443ec4032a",
    },
  }
  debug_inspect(
    @api.parse_board(data),
    content=(
      #|{
      #|  hostname: "8bd4da0c5599",
      #|  model: "Gigabyte Technology Co., Ltd. B760M AORUS ELITE AX",
      #|  release: "OpenWrt 24.10.8 r29233-443ec4032a",
      #|}
    ),
  )
}

///|
test "board reply without release is malformed" {
  let data : Json = { "hostname": "x", "model": "y" }
  try @api.parse_board(data) catch {
    err => assert_true(err is @ubus.Malformed(_))
  } noraise {
    _ => fail("expected a malformed reply")
  }
}

///|
test "board request calls system board" {
  let session = @ubus.parse_login(
    (
      #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa"}]}
    ),
  )
  json_inspect(@api.board_request(session), content={
    "jsonrpc": "2.0",
    "id": 1,
    "method": "call",
    "params": ["5f2dd1e9f6941a431275459678af32aa", "system", "board", {}],
  })
}
