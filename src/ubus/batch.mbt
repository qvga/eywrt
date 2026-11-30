///|
/// Several calls in one HTTP request. Each call gets the id of its position
/// (1, 2, ...) so replies can be matched whatever order they come back in.
pub fn batch(calls : Array[Json]) -> Json {
  Json::array(calls.mapi((index, call) => with_id(call, index + 1)))
}

///|
fn with_id(call : Json, id : Int32) -> Json {
  guard call is Object(fields) else { return call }
  let numbered = fields.copy()
  numbered["id"] = Json::number(id.to_double())
  Json::object(numbered)
}

///|
/// The data of each call in a batch reply, in request order. Raises the
/// error of the first call that failed.
pub fn parse_batch(
  text : StringView,
  count~ : Int32,
) -> Array[Json] raise UbusError {
  let reply = parse_json(text)
  // A failure of the whole batch (for example a parse error) is one object.
  guard reply is Array(replies) else {
    ignore(reply_data(reply))
    raise Malformed("expected a batch reply")
  }
  let by_id : Map[Int32, Json] = Map([])
  for item in replies {
    guard item is { "id": Number(number, ..), .. } else {
      raise Malformed("batch reply item has no id")
    }
    let id = number.to_int()
    guard id >= 1 && id <= count && !by_id.contains(id) else {
      raise Malformed("batch reply has an unexpected or repeated id")
    }
    by_id[id] = item
  }
  guard by_id.length() == count else {
    raise Malformed("batch reply is missing calls")
  }
  let data = []
  for id in 1..<=count {
    data.push(reply_data(by_id[id]))
  }
  data
}
