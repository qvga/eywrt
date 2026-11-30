///|
/// One staged change to the router's configuration.
#derive(Eq, Debug)
pub(all) enum Op {
  /// Create a named section with its options.
  Add(Section)
  /// Set options of an existing section.
  Set(config~ : String, section~ : String, values~ : Map[String, Value])
  /// Remove options from an existing section.
  Unset(config~ : String, section~ : String, options~ : Array[String])
  /// Remove a section.
  Delete(config~ : String, section~ : String)
}

///|
/// The config file this operation changes.
pub fn Op::config(self : Op) -> String {
  match self {
    Add(section) => section.config
    Set(config~, ..) | Unset(config~, ..) | Delete(config~, ..) => config
  }
}

///|
/// The ubus call that stages this operation in the session.
pub fn Op::request(self : Op, session : @ubus.SessionId) -> Json {
  match self {
    Add(section) =>
      @ubus.call(session, "uci", "add", {
        "config": Json::string(section.config),
        "type": Json::string(section.kind),
        "name": Json::string(section.name),
        "values": values_json(section.options),
      })
    Set(config~, section~, values~) =>
      @ubus.call(session, "uci", "set", {
        "config": Json::string(config),
        "section": Json::string(section),
        "values": values_json(values),
      })
    Unset(config~, section~, options~) =>
      @ubus.call(session, "uci", "delete", {
        "config": Json::string(config),
        "section": Json::string(section),
        "options": Json::array(options.map(option => Json::string(option))),
      })
    Delete(config~, section~) =>
      @ubus.call(session, "uci", "delete", {
        "config": Json::string(config),
        "section": Json::string(section),
      })
  }
}

///|
/// The operations that turn `current` into `desired`. Sections are matched
/// by config and name. When nothing differs the plan is empty, so running a
/// plan again after it was applied does nothing.
pub fn plan(current : Array[Section], desired : Array[Section]) -> Array[Op] {
  let ops = []
  for want in desired {
    match find(current, want) {
      None => ops.push(Add(want))
      Some(have) if have.kind != want.kind => {
        // UCI cannot change a section's type in place.
        ops.push(Delete(config=have.config, section=have.name))
        ops.push(Add(want))
      }
      Some(have) => ops.append(option_ops(have, want))
    }
  }
  for have in current {
    if find(desired, have) is None {
      ops.push(Delete(config=have.config, section=have.name))
    }
  }
  ops
}

///|
/// The section with the same config and name, if there is one.
fn find(sections : Array[Section], like : Section) -> Section? {
  for section in sections {
    if section.config == like.config && section.name == like.name {
      return Some(section)
    }
  }
  None
}

///|
/// The operations that change the options of `have` into those of `want`.
fn option_ops(have : Section, want : Section) -> Array[Op] {
  let values = Map([])
  for key, value in want.options {
    if have.options.get(key) != Some(value) {
      values[key] = value
    }
  }
  let unwanted = have.options
    .keys()
    .filter(key => !want.options.contains(key))
    .to_array()
  let ops = []
  if !values.is_empty() {
    ops.push(Set(config=have.config, section=have.name, values~))
  }
  if !unwanted.is_empty() {
    ops.push(Unset(config=have.config, section=have.name, options=unwanted))
  }
  ops
}
