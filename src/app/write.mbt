///|
/// Seconds the router waits for the confirmation before it restores the
/// previous configuration.
let rollback_timeout : Int32 = 30

///|
/// Starts a write that changes the dhcp host sections from what the router
/// has to what `change` returns. Does nothing when there is no difference,
/// or while another write is running.
fn change_hosts(
  dashboard : Dashboard,
  change : (Array[@uci.Section]) -> Array[@uci.Section],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.hosts is Ready(hosts) && !(dashboard.write is Busy(_)) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  let ops = @uci.plan(hosts, change(hosts))
  guard !ops.is_empty() else { return (LoggedIn(dashboard), @rabbita.none) }
  let requests = ops.map(op => op.request(dashboard.session))
  (
    LoggedIn({ ..dashboard, write: Busy(ops), }),
    post(@ubus.batch(requests), emit.map(reply => Staged(reply))),
  )
}

///|
/// Step 1 done: the operations are staged in the session. Next: apply.
fn staged(
  dashboard : Dashboard,
  reply : Result[String, Error],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.write is Busy(ops) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  let session = dashboard.session
  write_step(
    dashboard,
    decode_step(reply, text => {
      ignore(@ubus.parse_batch(text, count=ops.length()))
    }),
    problem="The change was not saved. The list was reloaded from the router.",
    on_failure=revert(session, ops, emit),
    next=(
      dashboard,
      post(
        @uci.apply_request(session, timeout=rollback_timeout),
        emit.map(reply => Applied(reply)),
      ),
    ),
  )
}

///|
/// Step 2 done: the router wrote the configuration and waits for the
/// confirmation. Next: confirm.
fn applied(
  dashboard : Dashboard,
  reply : Result[String, Error],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.write is Busy(ops) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  let session = dashboard.session
  write_step(
    dashboard,
    decode_step(reply, text => ignore(@ubus.parse_reply(text))),
    problem="The change was not saved. The list was reloaded from the router.",
    on_failure=revert(session, ops, emit),
    next=(
      dashboard,
      post(@uci.confirm_request(session), emit.map(reply => Confirmed(reply))),
    ),
  )
}

///|
/// Step 3 done: the router keeps the configuration. Reload what is shown.
fn confirmed(
  dashboard : Dashboard,
  reply : Result[String, Error],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.write is Busy(_) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  // Reload in both cases: after a failure the router restores the previous
  // configuration, and the list must show what the router really has.
  let reload = load_lists(dashboard.session, emit)
  write_step(
    dashboard,
    decode_step(reply, text => ignore(@ubus.parse_reply(text))),
    problem="The router did not confirm the change and restores the previous configuration.",
    on_failure=reload,
    next=({ ..dashboard, write: Idle, }, reload),
  )
}

///|
/// The error of one write step, if it failed.
fn decode_step(
  reply : Result[String, Error],
  check : (String) -> Unit raise,
) -> Error? {
  try decode(reply, check) catch {
    err => Some(err)
  } noraise {
    _ => None
  }
}

///|
/// Moves a write to its next step, or ends it. This is the one place that
/// decides what a failed step means, including an expired session.
fn write_step(
  dashboard : Dashboard,
  failure : Error?,
  problem~ : String,
  on_failure~ : @cmd.Cmd,
  next~ : (Dashboard, @cmd.Cmd),
) -> (Model, @cmd.Cmd) {
  match failure {
    None => (LoggedIn(next.0), next.1)
    Some(@ubus.AccessDenied as err) =>
      (LoggedOut(Login::empty(error=describe(err))), @rabbita.none)
    Some(err) =>
      (
        LoggedIn({
          ..dashboard,
          write: WriteFailed("\{problem} \{describe(err)}"),
        }),
        on_failure,
      )
  }
}

///|
/// Drops the staged changes of every config the operations touch. The lists
/// are reloaded afterwards (see `Reverted`): a failed write often means the
/// router's configuration is no longer what the page shows.
fn revert(
  session : @ubus.SessionId,
  ops : Array[@uci.Op],
  emit : @cmd.Emit[Msg],
) -> @cmd.Cmd {
  let configs = []
  for op in ops {
    if !configs.contains(op.config()) {
      configs.push(op.config())
    }
  }
  let reverts = configs.map(config => @uci.revert_request(session, config~))
  post(@ubus.batch(reverts), emit.map(_ => Reverted))
}
