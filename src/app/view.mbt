///|
using @html {
  button,
  div,
  form,
  h1,
  h2,
  header,
  input,
  label,
  main_,
  nothing,
  p,
  section,
  small,
  strong,
  table,
  tbody,
  td,
  text,
  th,
  thead,
  tr,
}

///|
fn view(model : Model, emit : @cmd.Emit[Msg]) -> Html {
  match model {
    LoggedOut(login) => login_view(login, emit)
    LoggedIn(dashboard) => dashboard_view(dashboard, emit)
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
fn dashboard_view(dashboard : Dashboard, emit : @cmd.Emit[Msg]) -> Html {
  let router = match dashboard.board {
    Ready(board) =>
      div([
        strong(board.hostname),
        text(" · \{board.release}"),
        div(small(board.model)),
      ])
    Loading => div(small("Loading router information…"))
    Failed(message) => div(class="error", message)
  }
  div([
    header([router, button(on_click=emit(Logout), "Log out")]),
    main_([devices_view(dashboard.devices, emit)]),
  ])
}

///|
fn devices_view(
  devices : Remote[Array[@api.Device]],
  emit : @cmd.Emit[Msg],
) -> Html {
  let body = match devices {
    Loading => p("Loading devices…")
    Failed(message) => p(class="error", message)
    Ready([]) => p("No devices have a DHCP lease.")
    Ready(devices) =>
      div(
        class="table-wrap",
        table([
          thead(
            tr([th("Name"), th("IPv4 address"), th("MAC address"), th("Lease")]),
          ),
          tbody(devices.map(device_row)),
        ]),
      )
  }
  section([
    div(class="section-head", [
      h2("Devices"),
      button(
        on_click=emit(RefreshDevices),
        disabled=devices is Loading,
        "Refresh",
      ),
    ]),
    body,
  ])
}

///|
fn device_row(device : @api.Device) -> Html {
  tr([
    td(device.name.unwrap_or("(no name)")),
    td("\{device.ipv4}"),
    td(class="mono", "\{device.mac}"),
    td(format_lease(device.expires_in)),
  ])
}
