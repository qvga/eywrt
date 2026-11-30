///|
/// A refusal that already carries its sentence.
suberror Refused {
  Refused(String)
}

///|
/// A sentence for a refused VLAN change.
fn describe_vlan_error(err : Error) -> String {
  match err {
    Refused(message) => message
    @domain.InvalidVlanId(_) => "VLAN ID must be a number from 1 to 4094."
    @domain.InvalidNetworkName(_) =>
      "Name must start with a lower-case letter and use only a–z, 0–9 and _, at most 11 characters."
    @domain.InvalidCidr(_) => "Router address must look like 192.168.20.1/24."
    @api.NoBridge => "This router has no bridge to put VLANs on."
    @api.IdTaken(id) if id.value == 1 => "VLAN 1 is kept for the LAN."
    @api.IdTaken(id) => "VLAN \{id} exists already."
    @api.NameTaken(name) => "The name \{name} is used by another network."
    @api.AddressOverlaps(network) =>
      "The address overlaps the subnet of \{network}."
    @api.NotAHostAddress(cidr) =>
      "\{cidr.address} is the first or last address of its subnet; pick one in between."
    @api.PrefixOutOfRange(_) => "The subnet must be between /16 and /24."
    @api.UnknownVlan(id) => "VLAN \{id} no longer exists. Refresh the list."
    @api.NotManaged(id) => "VLAN \{id} was not created by eywrt and stays."
    other => "\{other}"
  }
}

///|
/// Starts a write whose desired configuration may be refused. A refusal
/// writes nothing and is handed to `refused` as a sentence.
fn change_checked(
  dashboard : Dashboard,
  compute : (Array[@uci.Section]) -> Array[@uci.Section] raise,
  emit : @cmd.Emit[Msg],
  refused~ : (String) -> Dashboard,
) -> (Model, @cmd.Cmd) {
  guard dashboard.config is Ready(config) && !dashboard.write.in_progress() else {
    return (LoggedIn(dashboard), @rabbita.none)
  }
  try compute(config) catch {
    err => (LoggedIn(refused(describe_vlan_error(err))), @rabbita.none)
  } noraise {
    desired => change(dashboard, _ => desired, emit)
  }
}

///|
fn update_vlans(
  dashboard : Dashboard,
  msg : Msg,
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  let form = dashboard.vlan_form
  let with_form = (form : VlanForm) => {
    (LoggedIn({ ..dashboard, vlan_form: form, }), @rabbita.none)
  }
  match msg {
    EditVlanId(id) => with_form({ ..form, id, })
    EditVlanName(name) => with_form({ ..form, name, })
    EditVlanAddress(address) => with_form({ ..form, address, })
    CreateVlan =>
      change_checked(
        { ..dashboard, vlan_form: VlanForm::empty(), },
        config => {
          let id = @domain.VlanId::parse(form.id.trim())
          let name = @domain.NetworkName::parse(form.name.trim())
          let address = @domain.Cidr::parse(form.address.trim())
          @api.create_vlan(config, id~, name~, address~) catch {
            @api.AddressOverlaps(network) =>
              raise Refused("\{address} overlaps the subnet of \{network}.")
            err => raise err
          }
        },
        emit,
        refused=message => {
          ..dashboard,
          vlan_form: { ..form, error: Some(message), },
        },
      )
    DeleteVlan(id) =>
      change_checked(dashboard, config => @api.delete_vlan(config, id), emit, refused=message => {
        ..dashboard,
        write: WriteFailed(message),
      })
    SetPort(id, port, mode) =>
      change_checked(
        dashboard,
        config => @api.set_port(config, id, port, mode),
        emit,
        refused=message => { ..dashboard, write: WriteFailed(message), },
      )
    _ => (LoggedIn(dashboard), @rabbita.none)
  }
}
