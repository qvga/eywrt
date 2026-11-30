///|
test "reply data is returned" {
  let reply =
    #|{"jsonrpc":"2.0","id":2,"result":[0,{"dhcp_leases":[],"dhcp6_leases":[]}]}
  json_inspect(@ubus.parse_reply(reply), content={
    "dhcp_leases": [],
    "dhcp6_leases": [],
  })
}

///|
test "successful reply without data is an empty object" {
  json_inspect(
    @ubus.parse_reply(
      (
        #|{"jsonrpc":"2.0","id":1,"result":[0]}
      ),
    ),
    content={},
  )
}

///|
test "non-zero ubus status becomes the matching status" {
  let expected : Array[@ubus.Status] = [
    InvalidCommand,
    InvalidArgument,
    MethodNotFound,
    NotFound,
    NoData,
    PermissionDenied,
    Timeout,
    NotSupported,
    UnknownError,
    ConnectionFailed,
    Other(11),
  ]
  for i, status in expected {
    let reply = "{\"jsonrpc\":\"2.0\",\"id\":1,\"result\":[\{i + 1}]}"
    assert_eq(failure(() => @ubus.parse_reply(reply)), CallFailed(status))
  }
}

///|
test "expired session is access denied" {
  let reply =
    #|{"jsonrpc":"2.0","id":1,"error":{"code":-32002,"message":"Access denied"}}
  assert_eq(failure(() => @ubus.parse_reply(reply)), AccessDenied)
}

///|
test "other json-rpc errors keep code and message" {
  let reply =
    #|{"jsonrpc":"2.0","id":1,"error":{"code":-32000,"message":"Object not found"}}
  assert_eq(
    failure(() => @ubus.parse_reply(reply)),
    RpcError(code=-32000, message="Object not found"),
  )
}

///|
test "reply that is not json-rpc is malformed" {
  for
    reply in [
      "not json",
      "{}",
      "[]",
      (
        #|{"jsonrpc":"2.0","id":1,"result":[]}
      ),
      (
        #|{"jsonrpc":"2.0","id":1,"result":["0"]}
      ),
      (
        #|{"jsonrpc":"2.0","id":1,"error":{"code":"x"}}
      ),
    ] {
    assert_true(failure(() => @ubus.parse_reply(reply)) is Malformed(_))
  }
}
