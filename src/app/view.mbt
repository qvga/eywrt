///|
using @html {
  button,
  div,
  form,
  h1,
  h2,
  header,
  i,
  img,
  input,
  label,
  main_,
  nothing,
  p,
  section,
  span,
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
/// The band across the top of every screen: the name, then what the screen
/// knows about the router and the session.
fn band(content : Array[Html]) -> Html {
  let wordmark = h1(img(src="wordmark.svg", alt="eywrt", width=165, height=57))
  header(class="band", [wordmark, ..content])
}

///|
/// A titled frame: one job of the app.
fn frame(title : String, class~ : String = "", content : Array[Html]) -> Html {
  section(class="frame \{class}", [h2(title), ..content])
}

///|
fn login_view(login : Login, emit : @cmd.Emit[Msg]) -> Html {
  div(class="app", [
    band([]),
    main_(
      frame("Log in", class="login", [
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
      ]),
    ),
  ])
}

///|
fn dashboard_view(dashboard : Dashboard, emit : @cmd.Emit[Msg]) -> Html {
  let router = match dashboard.board {
    Ready(board) =>
      div(class="router", [
        strong(board.hostname),
        span(class="release", board.release),
        span(class="model", board.model),
      ])
    Loading => div(class="router", "Loading router information…")
    Failed(message) => div(class="router", message)
  }
  div(class="app", [
    band([router, button(class="quiet", on_click=emit(Logout), "Log out")]),
    main_(devices_view(dashboard, emit)),
  ])
}

///|
fn devices_view(dashboard : Dashboard, emit : @cmd.Emit[Msg]) -> Html {
  let refresh = button(
    on_click=emit(RefreshDevices),
    disabled=dashboard.devices is Loading,
    "Refresh",
  )
  let content = match dashboard.devices {
    Loading => [div(class="bar", [p("Loading devices…"), refresh])]
    Failed(message) => [div(class="bar", [p(class="error", message), refresh])]
    Ready(devices) => device_list(dashboard, devices, refresh, emit)
  }
  frame("Devices", content)
}

///|
/// What the user needs to know about saving and about missing data.
fn write_status(dashboard : Dashboard) -> Html {
  match (dashboard.write, dashboard.config) {
    (Busy(_), _) => p(class="status", "Saving…")
    (WriteFailed(message), _) => p(class="error", message)
    (Idle, Failed(message)) =>
      p(class="error", "Reservations could not be loaded. \{message}")
    (Idle, _) => nothing
  }
}

///|
/// The column titles, in order. They head the table on a wide screen and
/// label each value when the rows are stacked on a narrow one.
let columns : Array[String] = [
  "Name", "IPv4 address", "MAC address", "Lease", "Reservation",
]

///|
/// A table cell that carries its column title for the stacked layout.
fn cell(column : Int32, class~ : String = "", content : Array[Html]) -> Html {
  td(class~, [span(class="label", columns[column]), ..content])
}

///|
/// The summary line, any status, the table and the key to its marks.
fn device_list(
  dashboard : Dashboard,
  devices : Array[@api.Device],
  refresh : Html,
  emit : @cmd.Emit[Msg],
) -> Array[Html] {
  let hosts = match dashboard.config {
    Ready(hosts) => Some(hosts)
    _ => None
  }
  let busy = dashboard.write is Busy(_)
  let offline = hosts
    .map(hosts => @api.offline_reservations(hosts, devices))
    .unwrap_or([])
  let reserved = hosts
    .map(hosts => {
      devices
      .filter(device => @api.reservation_for(hosts, device.mac) is Some(_))
      .length()
    })
    .unwrap_or(0)
  let addresses = devices.map(device => device.ipv4)
  addresses.append(offline.map(reservation => reservation.ipv4))
  let summary = summary_line(addresses, reserved + offline.length())
  let bar = div(class="bar", [p(class="summary", summary), refresh])
  guard !addresses.is_empty() else {
    return [bar, write_status(dashboard), p("No devices have a DHCP lease.")]
  }
  let rows = devices.map(device => device_row(device, hosts, busy, emit))
  rows.append(offline.map(reservation => offline_row(reservation, busy, emit)))
  let head = columns.map(title => th(scope=Col, title))
  head.push(th(scope=Col, span(class="label", "Action")))
  [
    bar,
    write_status(dashboard),
    table([thead(tr(head)), tbody(rows)]),
    marks_key(),
  ]
}

///|
/// The mark that shows a reservation state. Its fill carries the meaning,
/// and the text beside it says the same, so colour is never the only signal.
fn mark(state : String) -> Html {
  i(class="mark \{state}", "")
}

///|
fn marks_key() -> Html {
  p(class="key", [
    span([mark("reserved"), text("reserved")]),
    span([mark("pending"), text("reserved, applies at next renewal")]),
    span([mark("none"), text("not reserved")]),
    span([mark("offline"), text("reserved, not connected")]),
  ])
}

///|
/// A row for a device that has a lease now.
fn device_row(
  device : @api.Device,
  hosts : Array[@uci.Section]?,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  let reserve = button(
    on_click=emit(Reserve(device)),
    disabled=busy,
    "Reserve address",
  )
  let (state, note, action) = match hosts {
    None => ("none", "Loading…", nothing)
    Some(hosts) =>
      match @api.reservation_for(hosts, device.mac) {
        None => ("none", "Not reserved", reserve)
        // The device keeps its old address until it renews the lease.
        Some(reservation) if reservation.ipv4 != device.ipv4 =>
          (
            "pending",
            "Reserved: \{reservation.ipv4} at next renewal",
            remove_button(reservation, busy, emit),
          )
        Some(reservation) =>
          ("reserved", "Reserved", remove_button(reservation, busy, emit))
      }
  }
  tr(class=state, [
    cell(0, class="name", [text(device.name.unwrap_or("(no name)"))]),
    cell(1, [text("\{device.ipv4}")]),
    cell(2, class="mac", [text("\{device.mac}")]),
    cell(3, [text(format_lease(device.expires_in))]),
    cell(4, class="reservation", [mark(state), span(note)]),
    td(class="action", action),
  ])
}

///|
/// A row for a reservation whose device has no lease now.
fn offline_row(
  reservation : @api.Reservation,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  tr(class="offline", [
    cell(0, class="name", [text(reservation.name.unwrap_or("(no name)"))]),
    cell(1, [text("\{reservation.ipv4}")]),
    cell(2, class="mac", [
      text(reservation.macs.map(mac => "\{mac}").join(", ")),
    ]),
    cell(3, [text("Not connected")]),
    cell(4, class="reservation", [mark("offline"), span("Reserved")]),
    td(class="action", remove_button(reservation, busy, emit)),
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
