///|
/// The login form. The password lives here only until login succeeds.
#derive(Eq)
struct Login {
  username : String
  password : String
  error : String?
  busy : Bool
}

///|
fn Login::empty(error? : String) -> Login {
  { username: "root", password: "", error, busy: false, }
}

///|
/// Data that comes from the router.
#derive(Eq)
enum Remote[T] {
  Loading
  Ready(T)
  Failed(String)
}

///|
/// What a logged-in user sees. A session exists exactly when this exists.
#derive(Eq)
struct Dashboard {
  session : @ubus.SessionId
  board : Remote[@api.Board]
  devices : Remote[Array[@api.Device]]
}

///|
#derive(Eq)
enum Model {
  LoggedOut(Login)
  LoggedIn(Dashboard)
}

///|
enum Msg {
  EditUsername(String)
  EditPassword(String)
  Submit
  LoginReplied(Result[String, Error])
  BoardReplied(Result[String, Error])
  RefreshDevices
  DevicesReplied(Result[String, Error])
  Logout
  /// A reply nobody needs to act on, such as the answer to `session destroy`.
  Ignored
}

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
    (LoggedIn(dashboard), RefreshDevices) =>
      (
        LoggedIn({ ..dashboard, devices: Loading, }),
        load_devices(dashboard.session, emit),
      )
    (LoggedIn(dashboard), DevicesReplied(reply)) =>
      (
        receive(dashboard, reply, text => @api.parse_devices(text), (
          dashboard,
          devices,
        ) => { ..dashboard, devices, }),
        @rabbita.none,
      )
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
        LoggedIn({ session, board: Loading, devices: Loading, }),
        @rabbita.batch([
          post(
            @api.board_request(session),
            emit.map(reply => BoardReplied(reply)),
          ),
          load_devices(session, emit),
        ]),
      )
  }
}

///|
fn load_devices(session : @ubus.SessionId, emit : @cmd.Emit[Msg]) -> @cmd.Cmd {
  post(@api.devices_request(session), emit.map(reply => DevicesReplied(reply)))
}

///|
/// Stores router data in the dashboard. This is the one place that decides
/// what an expired session means: back to the login form, for every call.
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
