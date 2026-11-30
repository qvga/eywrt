///|
/// A UCI option value: one string, or a list of strings (`list` options).
#derive(Eq, Debug)
pub(all) enum Value {
  Text(String)
  List(Array[String])
}

///|
/// One section of a UCI config file, for example a `host` in `dhcp`.
#derive(Eq, Debug)
pub(all) struct Section {
  config : String
  name : String
  /// The section type, for example `host`, `rule` or `bridge-vlan`.
  kind : String
  options : Map[String, Value]
}

///|
/// The request body that reads all sections of one type from a config.
pub fn get_request(
  session : @ubus.SessionId,
  config~ : String,
  kind~ : String,
) -> Json {
  @ubus.call(session, "uci", "get", {
    "config": Json::string(config),
    "type": Json::string(kind),
  })
}

///|
/// The sections in the data of a `uci get` reply, in file order.
pub fn parse_sections(
  config~ : String,
  data : Json,
) -> Array[Section] raise @ubus.UbusError {
  guard data is { "values": Object(entries), .. } else {
    raise @ubus.Malformed("uci get reply has no values object")
  }
  let indexed : Array[(Int32, Section)] = []
  for name, raw in entries {
    guard raw is { ".type": String(kind), ".index": Number(index, ..), .. } &&
      raw is Object(fields) else {
      raise @ubus.Malformed("uci section \{name} has no type or index")
    }
    let options = Map([])
    for key, value in fields {
      // Keys with a leading dot are UCI metadata, not options.
      if !key.has_prefix(".") {
        options[key] = parse_value(key, value)
      }
    }
    indexed.push((index.to_int(), { config, name, kind, options, }))
  }
  indexed.sort_by_key(pair => pair.0)
  indexed.map(pair => pair.1)
}

///|
fn parse_value(key : String, value : Json) -> Value raise @ubus.UbusError {
  match value {
    String(text) => Text(text)
    Array(items) =>
      List(
        items.map(item => {
          guard item is String(text) else {
            raise @ubus.Malformed("uci list option \{key} has a non-text item")
          }
          text
        }),
      )
    _ => raise @ubus.Malformed("uci option \{key} is not text or a list")
  }
}

///|
fn Value::json(self : Value) -> Json {
  match self {
    Text(text) => Json::string(text)
    List(items) => Json::array(items.map(item => Json::string(item)))
  }
}

///|
fn values_json(values : Map[String, Value]) -> Json {
  Json::object(
    Map::from_iter(values.iter().map(pair => (pair.0, pair.1.json()))),
  )
}
