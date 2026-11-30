///|
/// An emitter for tests: commands are built but never run.
let no_emit : @cmd.Emit[Msg] = @cmd.Emit(_ => @rabbita.none)

///|
fn step(model : Model, msg : Msg) -> Model {
  update(model, msg, no_emit).0
}

///|
/// A reply to a single call that succeeded without data.
let ok : Result[String, Error] = Ok(
  (
    #|{"jsonrpc":"2.0","id":1,"result":[0]}
  ),
)

///|
/// The text of a reply to a single call that ended with the given ubus
/// status code.
fn status_reply(code : Int32) -> String {
  "{\"jsonrpc\":\"2.0\",\"id\":1,\"result\":[\{code}]}"
}

///|
/// The text of a reply to a batch of one staged operation.
fn staged_reply(code : Int32) -> String {
  "[\{status_reply(code)}]"
}

///|
let expired : Result[String, Error] = Ok(
  (
    #|{"jsonrpc":"2.0","id":1,"error":{"code":-32002,"message":"Access denied"}}
  ),
)

///|
/// The laptop of the dev container's fake clients, with a lease.
fn laptop() -> @api.Device raise {
  let reply =
    #|[{"jsonrpc":"2.0","id":1,"result":[0,{"dhcp_leases":[{"expires":100,"hostname":"laptop","macaddr":"02:E4:00:00:00:01","ipaddr":"192.168.1.145"}]}]},{"jsonrpc":"2.0","id":2,"result":[0,{}]}]
  @api.parse_devices(reply)[0]
}

///|
/// A dashboard whose data has loaded, with the given host sections.
fn dashboard(hosts : Array[@uci.Section]) -> Dashboard raise {
  let session = @ubus.parse_login(
    (
      #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa"}]}
    ),
  )
  {
    session,
    board: Loading,
    devices: Ready([laptop()]),
    config: Ready(hosts),
    write: Idle,
  }
}

///|
/// A dashboard in the middle of the write that reserves the laptop.
fn reserving() -> Model raise {
  step(LoggedIn(dashboard([])), Reserve(laptop()))
}

///|
test "reserving a device stages one new section and makes the write busy" {
  guard reserving() is LoggedIn({ write: Busy([Add(section)]), .. }) else {
    fail("expected a busy write with one add")
  }
  assert_eq(section.name, "eywrt_host_02e400000001")
}

///|
test "reserving a device that is already reserved starts no write" {
  let hosts = @api.reserve([], laptop())
  let model = LoggedIn(dashboard(hosts))
  assert_true(step(model, Reserve(laptop())) == model)
}

///|
test "removing a reservation stages the delete of its section" {
  let hosts = @api.reserve([], laptop())
  let model = step(
    LoggedIn(dashboard(hosts)),
    Unreserve("eywrt_host_02e400000001"),
  )
  assert_true(
    model
    is LoggedIn(
      {
        write: Busy([Delete(config="dhcp", section="eywrt_host_02e400000001")]),
        ..
      },
    ),
  )
}

///|
test "no change starts before the reservations have loaded" {
  let model = LoggedIn({ ..dashboard([]), config: Loading, })
  assert_true(step(model, Reserve(laptop())) == model)
}

///|
test "second change is ignored while a write is busy" {
  // The router has one reservation, `nas`. While the write that reserves the
  // laptop is busy, removing `nas` must not replace the operations in flight.
  let nas : @uci.Section = {
    config: "dhcp",
    name: "nas",
    kind: "host",
    options: { "mac": Text("aa:bb:cc:00:11:22"), "ip": Text("192.168.1.20") },
  }
  let busy = step(LoggedIn(dashboard([nas])), Reserve(laptop()))
  assert_true(busy is LoggedIn({ write: Busy([Add(_)]), .. }))
  assert_true(step(busy, Unreserve("nas")) == busy)
}

///|
/// A write that the router applied and that waits for its confirmation.
fn confirming() -> Model raise {
  step(step(reserving(), Staged(Ok(staged_reply(0)))), Applied(ok))
}

///|
/// What the browser sees when it cannot reach the router.
let unreachable_router : Result[String, Error] = Err(
  Failure::Failure("NetworkError when attempting to fetch resource"),
)

///|
test "write is confirmed only after the router had time to apply it" {
  let busy = reserving()
  let after_stage = step(busy, Staged(Ok(staged_reply(0))))
  assert_true(after_stage == busy)
  // The confirmation waits: it must prove the browser can still reach the
  // router after the new configuration took effect.
  let after_apply = confirming()
  assert_true(after_apply is LoggedIn({ write: Confirming(_, tries=0), .. }))
  assert_true(step(after_apply, ConfirmNow) == after_apply)
  assert_true(step(after_apply, Confirmed(ok)) is LoggedIn({ write: Idle, .. }))
}

///|
test "confirmation is retried while the router cannot be reached" {
  let once = step(confirming(), Confirmed(unreachable_router))
  assert_true(once is LoggedIn({ write: Confirming(_, tries=1), .. }))
  let twice = step(once, Confirmed(unreachable_router))
  assert_true(twice is LoggedIn({ write: Confirming(_, tries=2), .. }))
}

///|
test "write fails when the router stays unreachable until it rolls back" {
  for model = confirming(), tries = 0; tries < 30; {
    match step(model, Confirmed(unreachable_router)) {
      LoggedIn({ write: Confirming(_, ..), .. }) as next =>
        continue next, tries + 1
      LoggedIn({ write: WriteFailed(_), .. }) => {
        // Retries every 2 s after 4 s must stop before the 30 s rollback.
        assert_true(4 + tries * 2 < 30)
        break
      }
      _ => fail("unexpected state")
    }
  } nobreak {
    fail("never gave up")
  }
}

///|
test "failure in any step ends the write with a message" {
  let busy = reserving()
  // Status 4: the router did not find a section the operation names.
  assert_true(
    step(busy, Staged(Ok(staged_reply(4))))
    is LoggedIn({ write: WriteFailed(_), .. }),
  )
  assert_true(
    step(busy, Applied(Ok(status_reply(5))))
    is LoggedIn({ write: WriteFailed(_), .. }),
  )
  // Status 5 to a confirmation: the router already restored the old state.
  assert_true(
    step(confirming(), Confirmed(Ok(status_reply(5))))
    is LoggedIn({ write: WriteFailed(_), .. }),
  )
  let no_connection : Result[String, Error] = Err(
    @ubus.Malformed("no connection"),
  )
  assert_true(
    step(busy, Applied(no_connection))
    is LoggedIn({ write: WriteFailed(_), .. }),
  )
}

///|
test "new change can start after a failed write" {
  let failed = step(reserving(), Staged(Ok(staged_reply(4))))
  assert_true(
    step(failed, Reserve(laptop())) is LoggedIn({ write: Busy(_), .. }),
  )
}

///|
test "expired session during a write returns to the login form" {
  let busy = reserving()
  for msg in [Staged(expired), Applied(expired)] {
    assert_true(step(busy, msg) is LoggedOut({ error: Some(_), .. }))
  }
  assert_true(
    step(confirming(), Confirmed(expired)) is LoggedOut({ error: Some(_), .. }),
  )
}

///|
test "write replies are ignored when no write is busy" {
  let idle = LoggedIn(dashboard([]))
  for
    msg in [
      Staged(Ok(staged_reply(0))),
      Applied(ok),
      Confirmed(ok),
      Confirmed(Ok(status_reply(5))),
      ConfirmNow,
    ] {
    assert_true(step(idle, msg) == idle)
  }
}

///|
test "config reply is stored in the dashboard" {
  // One host section in dhcp; firewall and network are empty.
  let reply : Result[String, Error] = Ok(
    (
      #|[{"jsonrpc":"2.0","id":1,"result":[0]},{"jsonrpc":"2.0","id":2,"result":[0]},{"jsonrpc":"2.0","id":3,"result":[0]},
      #| {"jsonrpc":"2.0","id":4,"result":[0,{"values":{"s1":{".type":"host",".name":"s1",".index":4,"mac":"02:e4:00:00:00:01","ip":"192.168.1.50"}}}]},
      #| {"jsonrpc":"2.0","id":5,"result":[0,{"values":{}}]},
      #| {"jsonrpc":"2.0","id":6,"result":[0,{"values":{}}]}]
    ),
  )
  let model = step(
    LoggedIn({ ..dashboard([]), config: Loading, }),
    ConfigReplied(reply),
  )
  guard model is LoggedIn({ config: Ready([section]), .. }) else {
    fail("expected one host section")
  }
  assert_eq(section.name, "s1")
}

///|
test "blocking a device stages its firewall rule" {
  let model = step(LoggedIn(dashboard([])), Block(laptop().mac, Some("laptop")))
  guard model is LoggedIn({ write: Busy([Add(rule)]), .. }) else {
    fail("expected one added rule")
  }
  assert_eq(rule.config, "firewall")
  assert_eq(rule.name, "eywrt_block_02e400000001")
}

///|
test "allowing a blocked device stages the delete of its rule" {
  let config = @api.block([], laptop().mac)
  let model = step(LoggedIn(dashboard(config)), Allow(laptop().mac))
  assert_true(
    model
    is LoggedIn(
      {
        write: Busy(
          [Delete(config="firewall", section="eywrt_block_02e400000001")],
        ),
        ..
      },
    ),
  )
}

///|
test "no change starts while a write waits for its confirmation" {
  let waiting = confirming()
  assert_true(step(waiting, Block(laptop().mac, None)) == waiting)
}

///|
test "refresh waits while a write is in progress" {
  // A refresh drops staged changes; during a write those are the write's.
  let busy = reserving()
  assert_true(step(busy, RefreshDevices) == busy)
  let waiting = confirming()
  assert_true(step(waiting, RefreshDevices) == waiting)
}
