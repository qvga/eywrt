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
/// A session exists exactly when the user is logged in.
#derive(Eq)
enum Model {
  LoggedOut(Login)
  LoggedIn(session~ : @ubus.SessionId, board~ : @api.Board?)
}

///|
enum Msg {
  EditUsername(String)
  EditPassword(String)
  Submit
  LoginReplied(Result[String, Error])
  BoardReplied(Result[String, Error])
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
    (LoggedOut(login), LoginReplied(reply)) =>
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
            LoggedIn(session~, board=None),
            post(
              @api.board_request(session),
              emit.map(reply => BoardReplied(reply)),
            ),
          )
      }
    (LoggedIn(session~, ..), BoardReplied(reply)) =>
      try
        decode(reply, text => @api.parse_board(@ubus.parse_reply(text)))
      catch {
        err => (LoggedOut(Login::empty(error=describe(err))), @rabbita.none)
      } noraise {
        board => (LoggedIn(session~, board=Some(board)), @rabbita.none)
      }
    (LoggedIn(session~, ..), Logout) =>
      (
        LoggedOut(Login::empty()),
        post(@ubus.logout(session), emit.map(_ => Ignored)),
      )
    _ => (model, @rabbita.none)
  }
}
