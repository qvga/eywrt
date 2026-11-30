///|
test "batch numbers calls by position" {
  let session = @ubus.parse_login(login_ok)
  json_inspect(
    @ubus.batch([
      @ubus.call(session, "luci-rpc", "getDHCPLeases", {}),
      @ubus.call(session, "luci-rpc", "getHostHints", {}),
    ]),
    content=[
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
    ],
  )
}

///|
test "batch reply data comes back in request order" {
  // Replies deliberately out of order.
  let reply =
    #|[{"jsonrpc":"2.0","id":2,"result":[0,{"b":2}]},{"jsonrpc":"2.0","id":1,"result":[0]}]
  json_inspect(@ubus.parse_batch(reply, count=2), content=[{}, { "b": 2 }])
}

///|
test "failed call in a batch raises its error" {
  let reply =
    #|[{"jsonrpc":"2.0","id":1,"result":[0,{}]},{"jsonrpc":"2.0","id":2,"error":{"code":-32002,"message":"Access denied"}}]
  assert_eq(failure(() => @ubus.parse_batch(reply, count=2)), AccessDenied)
}

///|
test "error for the whole batch is raised" {
  let reply =
    #|{"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"Parse error"}}
  assert_eq(
    failure(() => @ubus.parse_batch(reply, count=2)),
    RpcError(code=-32700, message="Parse error"),
  )
}

///|
test "batch reply with missing or unknown ids is malformed" {
  for
    reply in [
      (
        #|[{"jsonrpc":"2.0","id":1,"result":[0]}]
      ),
      (
        #|[{"jsonrpc":"2.0","id":1,"result":[0]},{"jsonrpc":"2.0","id":3,"result":[0]}]
      ),
      (
        #|[{"jsonrpc":"2.0","id":1,"result":[0]},{"jsonrpc":"2.0","id":1,"result":[0]}]
      ),
      (
        #|{"jsonrpc":"2.0","id":1,"result":[0]}
      ),
      // Ids start at 1.
      (
        #|[{"jsonrpc":"2.0","id":0,"result":[0]},{"jsonrpc":"2.0","id":1,"result":[0]}]
      ),
      // One id repeated although every expected id is present.
      (
        #|[{"jsonrpc":"2.0","id":1,"result":[0]},{"jsonrpc":"2.0","id":1,"result":[0]},{"jsonrpc":"2.0","id":2,"result":[0]}]
      ),
      "not json",
    ] {
    assert_true(
      failure(() => @ubus.parse_batch(reply, count=2)) is Malformed(_),
    )
  }
}
