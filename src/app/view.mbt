///|
using @html {
  button,
  div,
  form,
  h1,
  header,
  input,
  label,
  main_,
  nothing,
  p,
  small,
  strong,
  text,
}

///|
fn view(model : Model, emit : @cmd.Emit[Msg]) -> Html {
  match model {
    LoggedOut(login) => login_view(login, emit)
    LoggedIn(board~, ..) => dashboard_view(board, emit)
  }
}

///|
fn login_view(login : Login, emit : @cmd.Emit[Msg]) -> Html {
  main_(class="login", [
    h1("eywrt"),
    form(on_submit=emit(Submit), [
      label([
        text("Username"),
        input(
          input_type=Text,
          name="username",
          value=login.username,
          auto_complete="username",
          required=true,
          on_input=emit.map(value => EditUsername(value)),
        ),
      ]),
      label([
        text("Password"),
        input(
          input_type=Password,
          name="password",
          value=login.password,
          auto_complete="current-password",
          autofocus=true,
          on_input=emit.map(value => EditPassword(value)),
        ),
      ]),
      button(
        type_="submit",
        disabled=login.busy,
        if login.busy {
          "Logging in…"
        } else {
          "Log in"
        },
      ),
    ]),
    match login.error {
      Some(message) => p(class="error", message)
      None => nothing
    },
  ])
}

///|
fn dashboard_view(board : @api.Board?, emit : @cmd.Emit[Msg]) -> Html {
  let router = match board {
    Some(board) =>
      div([
        strong(board.hostname),
        text(" · \{board.release}"),
        div(small(board.model)),
      ])
    None => div(small("Loading router information…"))
  }
  div([
    header([router, button(on_click=emit(Logout), "Log out")]),
    main_([p("Logged in.")]),
  ])
}
