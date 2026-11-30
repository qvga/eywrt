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
    main_([devices_view(dashboard, emit), vlans_view(dashboard, emit)]),
  ])
}

///|
fn devices_view(dashboard : Dashboard, emit : @cmd.Emit[Msg]) -> Html {
  let refresh = button(
    on_click=emit(RefreshDevices),
    disabled=dashboard.devices is Loading || dashboard.write.in_progress(),
    "Refresh",
  )
  let content = match dashboard.devices {
    Loading =>
      [
        div(class="bar", [p("Loading devices…"), refresh]),
        write_status(dashboard),
      ]
    Failed(message) =>
      [
        div(class="bar", [p(class="error", message), refresh]),
        write_status(dashboard),
      ]
    Ready(devices) => device_list(dashboard, devices, refresh, emit)
  }
  frame("Devices", content)
}

///|
/// What the user needs to know about saving and about missing data.
fn write_status(dashboard : Dashboard) -> Html {
  match (dashboard.write, dashboard.config) {
    (Busy(_), _) => p(class="status", "Saving…")
    (Confirming(_, ..), _) =>
      p(class="status", "Saved. Checking the router can still be reached…")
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
  "Name", "IPv4 address", "MAC address", "Lease", "Reservation", "Access",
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
  let config = match dashboard.config {
    Ready(config) => Some(config)
    _ => None
  }
  let busy = dashboard.write.in_progress()
  let offline = config
    .map(config => @api.offline_reservations(config, devices))
    .unwrap_or([])
  // Blocked devices with neither a lease nor a reservation still need a row,
  // or they could never be allowed again.
  let offline_blocked = config
    .map(config => {
      @api.blocked_macs(config).filter(mac => {
        !devices.any(device => device.mac == mac) &&
        !offline.any(reservation => reservation.macs.contains(mac))
      })
    })
    .unwrap_or([])
  let reserved = config
    .map(config => {
      devices
      .filter(device => @api.reservation_for(config, device.mac) is Some(_))
      .length()
    })
    .unwrap_or(0)
  let addresses = devices.map(device => device.ipv4)
  addresses.append(offline.map(reservation => reservation.ipv4))
  let summary = summary_line(addresses, reserved + offline.length())
  let bar = div(class="bar", [p(class="summary", summary), refresh])
  guard !(addresses.is_empty() && offline_blocked.is_empty()) else {
    return [bar, write_status(dashboard), p("No devices have a DHCP lease.")]
  }
  let rows = devices.map(device => device_row(device, config, busy, emit))
  rows.append(
    offline.map(reservation => offline_row(reservation, config, busy, emit)),
  )
  rows.append(offline_blocked.map(mac => blocked_row(mac, busy, emit)))
  [
    bar,
    write_status(dashboard),
    div(
      class="table-wrap",
      table([thead(tr(columns.map(title => th(scope=Col, title)))), tbody(rows)]),
    ),
    marks_key(),
  ]
}

///|
/// The mark that shows a state. Its fill carries the meaning, and the text
/// beside it says the same, so colour is never the only signal.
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
    span([mark("blocked"), text("blocked")]),
  ])
}

///|
/// The reservation state of `mac` with the button that changes it.
fn reservation_cell(
  device : @api.Device?,
  reservation : @api.Reservation?,
  config : Array[@uci.Section],
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  let (state, note, action) = match (reservation, device) {
    (None, Some(device)) =>
      (
        "none",
        "Not reserved",
        button(on_click=emit(Reserve(device)), disabled=busy, "Reserve address"),
      )
    (None, None) => ("none", "Not reserved", nothing)
    // The device keeps its old address until it renews the lease.
    (Some(reservation), Some(device)) if reservation.ipv4 != device.ipv4 =>
      (
        "pending",
        pending_note(config, reservation.ipv4, device.ipv4),
        remove_button(reservation, busy, emit),
      )
    (Some(reservation), None) =>
      ("offline", "Reserved", remove_button(reservation, busy, emit))
    (Some(reservation), Some(_)) =>
      ("reserved", "Reserved", remove_button(reservation, busy, emit))
  }
  cell(4, class="state reservation \{state}", [
    mark(state),
    span(class="note", note),
    action,
  ])
}

///|
/// What a reservation for another address than the device has means. The
/// device moves to it at its next renewal, unless the reserved address is on
/// another network than the device: then dnsmasq does not use it at all.
fn pending_note(
  config : Array[@uci.Section],
  reserved : @domain.Ipv4,
  current : @domain.Ipv4,
) -> String {
  match (@api.network_of(config, reserved), @api.network_of(config, current)) {
    (Some(there), Some(here)) if there != here =>
      "Reserved: \{reserved} on \{there}; the device is on \{here}"
    _ => "Reserved: \{reserved} at next renewal"
  }
}

///|
/// Whether `mac` may use the router, with the button that changes it.
fn access_cell(
  mac : @domain.Mac,
  name : String?,
  blocked : Bool,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  if blocked {
    cell(5, class="state access blocked", [
      mark("blocked"),
      span(class="note", "Blocked"),
      button(on_click=emit(Allow(mac)), disabled=busy, "Allow"),
    ])
  } else {
    cell(5, class="state access", [
      mark("none"),
      span(class="note", "Allowed"),
      button(
        class="quiet",
        on_click=emit(Block(mac, name)),
        disabled=busy,
        "Block",
      ),
    ])
  }
}

///|
/// A row for a device that has a lease now.
fn device_row(
  device : @api.Device,
  config : Array[@uci.Section]?,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  let cells = [
    cell(0, class="name", [text(device.name.unwrap_or("(no name)"))]),
    cell(1, [text("\{device.ipv4}")]),
    cell(2, class="mac", [text("\{device.mac}")]),
    cell(3, [text(format_lease(device.expires_in))]),
  ]
  match config {
    None => cells.push(cell(4, [text("Loading…")]))
    Some(config) => {
      let reservation = @api.reservation_for(config, device.mac)
      let blocked = @api.is_blocked(config, device.mac)
      cells.push(
        reservation_cell(Some(device), reservation, config, busy, emit),
      )
      cells.push(access_cell(device.mac, device.name, blocked, busy, emit))
    }
  }
  tr(cells)
}

///|
/// A row for a reservation whose device has no lease now.
fn offline_row(
  reservation : @api.Reservation,
  config : Array[@uci.Section]?,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  let mac = reservation.macs[0]
  let blocked = config
    .map(config => @api.is_blocked(config, mac))
    .unwrap_or(false)
  tr(class="offline", [
    cell(0, class="name", [text(reservation.name.unwrap_or("(no name)"))]),
    cell(1, [text("\{reservation.ipv4}")]),
    cell(2, class="mac", [
      text(reservation.macs.map(mac => "\{mac}").join(", ")),
    ]),
    cell(3, class="absent", [text("Not connected")]),
    reservation_cell(None, Some(reservation), [], busy, emit),
    access_cell(mac, reservation.name, blocked, busy, emit),
  ])
}

///|
/// A row for a blocked device that has neither a lease nor a reservation.
fn blocked_row(mac : @domain.Mac, busy : Bool, emit : @cmd.Emit[Msg]) -> Html {
  tr(class="offline", [
    cell(0, class="name", [text("(no name)")]),
    cell(1, [text("—")]),
    cell(2, class="mac", [text("\{mac}")]),
    cell(3, class="absent", [text("Not connected")]),
    reservation_cell(None, None, [], busy, emit),
    access_cell(mac, None, true, busy, emit),
  ])
}

///|
fn remove_button(
  reservation : @api.Reservation,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  button(
    class="quiet",
    on_click=emit(Unreserve(reservation.section)),
    disabled=busy,
    "Remove",
  )
}
