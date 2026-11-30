///|
fn update(model : Model, msg : Msg, emit : @cmd.Emit[Msg]) -> (Model, @cmd.Cmd) {
  match (model, msg) {
    (LoggedOut(login), EditUsername(username)) =>
      (LoggedOut({ ..login, username, }), @rabbita.none)
    (LoggedOut(login), EditPassword(password)) =>
      (LoggedOut({ ..login, password, }), @rabbita.none)
    (LoggedOut(login), Submit) if !login.busy =>
      (
        LoggedOut({ ..login, busy: true, error: None, }),
        post(
          @ubus.login(username=login.username, password=login.password),
          emit.map(reply => LoginReplied(reply)),
        ),
      )
    (LoggedOut(login), LoginReplied(reply)) => logged_in(login, reply, emit)
    (LoggedIn(dashboard), BoardReplied(reply)) =>
      (
        receive(
          dashboard,
          reply,
          text => @api.parse_board(@ubus.parse_reply(text)),
          (dashboard, board) => { ..dashboard, board, },
        ),
        @rabbita.none,
      )
    (LoggedIn(dashboard), RefreshDevices) if !dashboard.write.in_progress() =>
      (
        LoggedIn({ ..dashboard, devices: Loading, }),
        load_lists(dashboard.session, emit),
      )
    (LoggedIn(dashboard), DevicesReplied(reply)) =>
      (
        receive(dashboard, reply, text => @api.parse_devices(text), (
          dashboard,
          devices,
        ) => { ..dashboard, devices, }),
        @rabbita.none,
      )
    (LoggedIn(dashboard), ConfigReplied(reply)) =>
      (
        receive(dashboard, reply, text => @api.parse_config(text), (
          dashboard,
          config,
        ) => { ..dashboard, config, }),
        @rabbita.none,
      )
    (LoggedIn(dashboard), Reserve(device)) =>
      change(dashboard, config => @api.reserve(config, device), emit)
    (LoggedIn(dashboard), Unreserve(section)) =>
      change(dashboard, config => @api.unreserve(config, section), emit)
    (LoggedIn(dashboard), Block(mac, name)) =>
      change(dashboard, config => @api.block(config, mac, name?), emit)
    (LoggedIn(dashboard), Allow(mac)) =>
      change(dashboard, config => @api.unblock(config, mac), emit)
    (
      LoggedIn(dashboard),
      EditVlanId(_)
      | EditVlanName(_)
      | EditVlanAddress(_)
      | CreateVlan
      | DeleteVlan(_)
      | SetPort(_),
    ) => update_vlans(dashboard, msg, emit)
    (LoggedIn(dashboard), Staged(reply)) => staged(dashboard, reply, emit)
    (LoggedIn(dashboard), Applied(reply)) => applied(dashboard, reply, emit)
    (LoggedIn(dashboard), ConfirmNow) => confirm_now(dashboard, emit)
    (LoggedIn(dashboard), Confirmed(reply)) => confirmed(dashboard, reply, emit)
    (LoggedIn(dashboard), Logout) =>
      (
        LoggedOut(Login::empty()),
        post(@ubus.logout(dashboard.session), emit.map(_ => Ignored)),
      )
    _ => (model, @rabbita.none)
  }
}

///|
/// After a login reply: open the dashboard and load its data, or show why not.
fn logged_in(
  login : Login,
  reply : Result[String, Error],
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  try decode(reply, text => @ubus.parse_login(text)) catch {
    @ubus.CallFailed(PermissionDenied) =>
      (
        LoggedOut({
          ..login,
          busy: false,
          error: Some("Wrong username or password."),
        }),
        @rabbita.none,
      )
    err =>
      (
        LoggedOut({ ..login, busy: false, error: Some(describe(err)), }),
        @rabbita.none,
      )
  } noraise {
    session =>
      (
        LoggedIn({
          session,
          board: Loading,
          devices: Loading,
          config: Loading,
          write: Idle,
          vlan_form: VlanForm::empty(),
        }),
        @rabbita.batch([
          post(
            @api.board_request(session),
            emit.map(reply => BoardReplied(reply)),
          ),
          load_lists(session, emit),
        ]),
      )
  }
}

///|
/// Loads what the device list shows: devices and reservations.
fn load_lists(session : @ubus.SessionId, emit : @cmd.Emit[Msg]) -> @cmd.Cmd {
  @rabbita.batch([
    post(
      @api.devices_request(session),
      emit.map(reply => DevicesReplied(reply)),
    ),
    post(@api.config_request(session), emit.map(reply => ConfigReplied(reply))),
  ])
}

///|
/// Stores router data in the dashboard. This is the one place that decides
/// what an expired session means for a read: back to the login form.
fn[T] receive(
  dashboard : Dashboard,
  reply : Result[String, Error],
  parse : (String) -> T raise,
  store : (Dashboard, Remote[T]) -> Dashboard,
) -> Model {
  try decode(reply, parse) catch {
    @ubus.AccessDenied as err => LoggedOut(Login::empty(error=describe(err)))
    err => LoggedIn(store(dashboard, Failed(describe(err))))
  } noraise {
    value => LoggedIn(store(dashboard, Ready(value)))
  }
}
