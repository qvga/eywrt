///|
using @html {option, select}

///|
fn vlans_view(dashboard : Dashboard, emit : @cmd.Emit[Msg]) -> Html {
  let content = match dashboard.config {
    Loading => [p("Loading VLANs…")]
    Failed(message) => [p(class="error", message)]
    Ready(config) =>
      match @api.switch_of(config) {
        None => [p("This router has no bridge to put VLANs on.")]
        Some(sw) => vlan_content(dashboard, sw, emit)
      }
  }
  frame("VLANs", class="vlans", content)
}

///|
fn vlan_content(
  dashboard : Dashboard,
  sw : @api.Switch,
  emit : @cmd.Emit[Msg],
) -> Array[Html] {
  let busy = dashboard.write.in_progress()
  let status = if sw.vlans.is_empty() {
    p(
      class="summary",
      "VLAN filtering is off: every port of \{sw.bridge} is in the LAN. The first VLAN you create moves the LAN to VLAN 1 on every port, so nothing changes for it.",
    )
  } else {
    let count = if sw.vlans.length() == 1 {
      "1 VLAN"
    } else {
      "\{sw.vlans.length()} VLANs"
    }
    p(class="summary", "\{count} on \{sw.bridge} · \{sw.ports.length()} ports")
  }
  let head = [
    th(scope=Col, "VLAN"),
    th(scope=Col, "Network"),
    th(scope=Col, "Router address"),
  ]
  head.append(sw.ports.map(port => th(scope=Col, class="port", port)))
  head.push(th(scope=Col, span(class="label", "Delete")))
  let table_part = if sw.vlans.is_empty() {
    nothing
  } else {
    div(
      class="table-wrap",
      table(class="vlan-table", [
        thead(tr(head)),
        tbody(sw.vlans.map(vlan => vlan_row(vlan, busy, emit))),
      ]),
    )
  }
  [status, table_part, vlan_form(dashboard.vlan_form, busy, emit)]
}

///|
fn vlan_row(vlan : @api.Vlan, busy : Bool, emit : @cmd.Emit[Msg]) -> Html {
  let address = match vlan.address {
    Some(cidr) => "\{cidr}"
    None => "—"
  }
  let cells = [
    td(class="name", [span(class="label", "VLAN"), text("\{vlan.id}")]),
    td([span(class="label", "Network"), text(vlan.network.unwrap_or("—"))]),
    td([span(class="label", "Router address"), text(address)]),
  ]
  cells.append(
    vlan.ports.map(pair => {
      let (port, mode) = pair
      td(class="port", [
        span(class="label", port),
        port_select(vlan.id, port, mode, busy, emit),
      ])
    }),
  )
  let delete = if vlan.managed {
    button(
      class="quiet",
      on_click=emit(DeleteVlan(vlan.id)),
      disabled=busy,
      "Delete VLAN \{vlan.id}",
    )
  } else {
    nothing
  }
  cells.push(td(class="delete", delete))
  tr(cells)
}

///|
let modes : Array[(String, @api.PortMode, String)] = [
  ("off", Off, "–  off"),
  ("untagged", Untagged, "U  untagged"),
  ("tagged", Tagged, "T  tagged"),
]

///|
/// A select that sets how `port` carries VLAN `id`.
fn port_select(
  id : @domain.VlanId,
  port : String,
  mode : @api.PortMode,
  busy : Bool,
  emit : @cmd.Emit[Msg],
) -> Html {
  let current = modes.search_by(m => m.1 == mode).unwrap_or(0)
  select(
    class="mode \{modes[current].0}",
    title="\{port} in VLAN \{id}",
    disabled=busy,
    on_change=emit.map(value => {
      let index = modes.search_by(m => m.0 == value).unwrap_or(current)
      SetPort(id, port, modes[index].1)
    }),
    modes.mapi((index, m) => option(value=m.0, selected=index == current, m.2)),
  )
}

///|
fn vlan_form(state : VlanForm, busy : Bool, emit : @cmd.Emit[Msg]) -> Html {
  div(class="vlan-form", [
    form(on_submit=emit(CreateVlan), [
      label([
        text("VLAN ID"),
        input(
          input_type=Text,
          name="vlan",
          value=state.id,
          placeholder="20",
          inputmode="numeric",
          on_input=emit.map(value => EditVlanId(value)),
        ),
      ]),
      label([
        text("Network name"),
        input(
          input_type=Text,
          name="network",
          value=state.name,
          placeholder="guest",
          on_input=emit.map(value => EditVlanName(value)),
        ),
      ]),
      label([
        text("Router address"),
        input(
          input_type=Text,
          name="address",
          value=state.address,
          placeholder="192.168.20.1/24",
          on_input=emit.map(value => EditVlanAddress(value)),
        ),
      ]),
      button(type_="submit", disabled=busy, "Create VLAN"),
    ]),
    p(
      class="hint",
      "A new VLAN is its own network: the router hands out .100–.249 by DHCP and answers DNS. Devices on it reach the internet, not the LAN.",
    ),
    match state.error {
      Some(message) => p(class="error", message)
      None => nothing
    },
  ])
}
