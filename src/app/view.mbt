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
    main_([devices_view(dashboard, emit)]),
  ])
}

///|
fn devices_view(dashboard : Dashboard, emit : @cmd.Emit[Msg]) -> Html {
  let body = match dashboard.devices {
    Loading => p("Loading devices…")
    Failed(message) => p(class="error", message)
    Ready(devices) => device_table(dashboard, devices, emit)
  }
  section([
    div(class="section-head", [
      h2("Devices"),
      button(
        on_click=emit(RefreshDevices),
        disabled=dashboard.devices is Loading,
        "Refresh",
      ),
    ]),
    write_status(dashboard),
    body,
  ])
}

///|
/// What the user needs to know about saving and about missing data.
fn write_status(dashboard : Dashboard) -> Html {
  match (dashboard.write, dashboard.hosts) {
    (Busy(_), _) => p("Saving…")
    (WriteFailed(message), _) => p(class="error", message)
    (Idle, Failed(message)) =>
      p(class="error", "Reservations could not be loaded. \{message}")
    (Idle, _) => nothing
  }
}

///|
fn device_table(
  dashboard : Dashboard,
  devices : Array[@api.Device],
  emit : @cmd.Emit[Msg],
) -> Html {
  let hosts = match dashboard.hosts {
    Ready(hosts) => Some(hosts)
    _ => None
  }
  let busy = dashboard.write is Busy(_)
  let offline = hosts
    .map(hosts => @api.offline_reservations(hosts, devices))
    .unwrap_or([])
  guard !(devices.is_empty() && offline.is_empty()) else {
    return p("No devices have a DHCP lease.")
  }
  let rows = devices.map(device => device_row(device, hosts, busy, emit))
  rows.append(offline.map(reservation => offline_row(reservation, busy, emit)))
  div(
    class="table-wrap",
    table([
      thead(
        tr([
          th("Name"),
          th("IPv4 address"),
          th("MAC address"),
          th("Lease"),
          th("Reservation"),
        ]),
      ),
      tbody(rows),
    ]),
  )
}

///|
/// A row for a device that has a lease now.
fn device_row(
  device : @api.Device,
  hosts : Array[@uci.Section]?,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  let reservation = match hosts {
    None => td("…")
    Some(hosts) =>
      match @api.reservation_for(hosts, device.mac) {
        None =>
          td(
            button(
              on_click=emit(Reserve(device)),
              disabled=busy,
              "Reserve address",
            ),
          )
        Some(reservation) => {
          // The device keeps its old address until it renews the lease.
          let label = if reservation.ipv4 == device.ipv4 {
            "Reserved "
          } else {
            "Reserved: \{reservation.ipv4} at next renewal "
          }
          td([text(label), remove_button(reservation, busy, emit)])
        }
      }
  }
  tr([
    td(device.name.unwrap_or("(no name)")),
    td("\{device.ipv4}"),
    td(class="mono", "\{device.mac}"),
    td(format_lease(device.expires_in)),
    reservation,
  ])
}

///|
/// A row for a reservation whose device has no lease now.
fn offline_row(
  reservation : @api.Reservation,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  tr([
    td(reservation.name.unwrap_or("(no name)")),
    td("\{reservation.ipv4}"),
    td(class="mono", reservation.macs.map(mac => "\{mac}").join(", ")),
    td("Not connected"),
    td([text("Reserved "), remove_button(reservation, busy, emit)]),
  ])
}

///|
fn remove_button(
  reservation : @api.Reservation,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  button(
    on_click=emit(Unreserve(reservation.section)),
    disabled=busy,
    "Remove reservation",
  )
}
