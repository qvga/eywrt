///|
test "login request uses the anonymous session" {
  json_inspect(@ubus.login(username="root", password="secret"), content={
    "jsonrpc": "2.0",
    "id": 1,
    "method": "call",
    "params": [
      "00000000000000000000000000000000",
      "session",
      "login",
      { "username": "root", "password": "secret" },
    ],
  })
}

///|
test "calls after login carry the session id from the login reply" {
  let session = @ubus.parse_login(login_ok)
  json_inspect(@ubus.call(session, "system", "board", {}), content={
    "jsonrpc": "2.0",
    "id": 1,
    "method": "call",
    "params": ["5f2dd1e9f6941a431275459678af32aa", "system", "board", {}],
  })
}

///|
test "login with wrong password is permission denied" {
  assert_eq(
    failure(() => {
      @ubus.parse_login(
        (
          #|{"jsonrpc":"2.0","id":1,"result":[6]}
        ),
      )
    }),
    CallFailed(PermissionDenied),
  )
}

///|
test "login reply without a session id is malformed" {
  let reply =
    #|{"jsonrpc":"2.0","id":1,"result":[0,{"timeout":300}]}
  assert_true(failure(() => @ubus.parse_login(reply)) is Malformed(_))
}

///|
test "logout destroys the session on the router" {
  let session = @ubus.parse_login(login_ok)
  json_inspect(@ubus.logout(session), content={
    "jsonrpc": "2.0",
    "id": 1,
    "method": "call",
    "params": ["5f2dd1e9f6941a431275459678af32aa", "session", "destroy", {}],
  })
}
