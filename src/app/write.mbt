///|
/// Seconds the router waits for the confirmation before it restores the
/// previous configuration.
let rollback_timeout : Int32 = 30

///|
/// Starts a write that changes the router configuration from what it has
/// to what `change` returns. Does nothing when there is no difference,
/// or while another write is running.
fn change(
  dashboard : Dashboard,
  change : (Array[@uci.Section]) -> Array[@uci.Section],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.config is Ready(current) && !dashboard.write.in_progress() else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  let ops = @uci.plan(current, change(current))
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
    on_failure=load_lists(session, emit),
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
/// Milliseconds to wait after an apply before the first confirmation: the
/// router needs this long to restart what the change affects.
let confirm_holdoff : Int32 = 4000

///|
/// Milliseconds between confirmations that could not reach the router.
let confirm_retry : Int32 = 2000

///|
/// Confirmations to try before giving up. The last one must leave before
/// the router's rollback timeout ends.
let confirm_tries : Int32 = (rollback_timeout * 1000 - confirm_holdoff) /
  confirm_retry -
  2

///|
/// Step 2 done: the router wrote the configuration and restores the old one
/// unless it is confirmed. Next: wait, then confirm. A confirmation that
/// arrives proves the browser can still reach the router.
fn applied(
  dashboard : Dashboard,
  reply : Result[String, Error],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.write is Busy(ops) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  write_step(
    dashboard,
    decode_step(reply, text => ignore(@ubus.parse_reply(text))),
    problem="The change was not saved. The list was reloaded from the router.",
    on_failure=load_lists(dashboard.session, emit),
    next=(
      { ..dashboard, write: Confirming(ops, tries=0), },
      @rabbita.delay(emit(ConfirmNow), confirm_holdoff),
    ),
  )
}

///|
fn confirm_now(
  dashboard : Dashboard,
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  guard dashboard.write is Confirming(_, ..) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  (
    LoggedIn(dashboard),
    post(
      @uci.confirm_request(dashboard.session),
      emit.map(reply => Confirmed(reply)),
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
  guard dashboard.write is Confirming(ops, tries~) else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  let failure = decode_step(reply, text => ignore(@ubus.parse_reply(text)))
  // A confirmation that did not reach the router is tried again; the router
  // may still be restarting its network.
  if failure is Some(err) &&
    !(err is @ubus.UbusError::_) &&
    tries < confirm_tries {
    return (
      LoggedIn({ ..dashboard, write: Confirming(ops, tries=tries + 1), }),
      @rabbita.delay(emit(ConfirmNow), confirm_retry),
    )
  }
  // Reload in both cases: after a failure the router restores the previous
  // configuration, and the list must show what the router really has.
  let reload = load_lists(dashboard.session, emit)
  write_step(
    dashboard,
    failure,
    problem="The router could not be confirmed and restores the previous configuration.",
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
