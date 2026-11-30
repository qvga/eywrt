///|
/// A rpcd session id. Only `login` creates one.
#derive(Eq, Debug)
pub struct SessionId {
  priv text : String
}

///|
/// The request body for one ubus call. The JSON-RPC id is always 1: over
/// HTTP every request has its own response, so ids never need matching.
pub fn call(
  session : SessionId,
  object : String,
  procedure : String,
  args : Json,
) -> Json {
  {
    "jsonrpc": "2.0",
    "id": 1,
    "method": "call",
    "params": [
      Json::string(session.text),
      Json::string(object),
      Json::string(procedure),
      args,
    ],
  }
}

///|
/// The data of a ubus reply. A successful call without data gives `{}`.
pub fn parse_reply(text : StringView) -> Json raise UbusError {
  reply_data(parse_json(text))
}

///|
fn parse_json(text : StringView) -> Json raise UbusError {
  @json.parse(text) catch {
    _ => raise Malformed("reply is not JSON")
  }
}

///|
/// The data of one JSON-RPC reply object, or the error it carries.
fn reply_data(reply : Json) -> Json raise UbusError {
  match reply {
    { "result": [Number(code, ..), ..], .. } if code != 0 =>
      raise CallFailed(status_of(code.to_int()))
    { "result": [Number(_, ..)], .. } => {}
    { "result": [Number(_, ..), data, ..], .. } => data
    { "error": { "code": Number(-32002, ..), .. }, .. } => raise AccessDenied
    {
      "error": { "code": Number(code, ..), "message": String(message), .. },
      ..
    } => raise RpcError(code=code.to_int(), message~)
    _ => raise Malformed("reply is not a JSON-RPC result or error")
  }
}

///|
fn status_of(code : Int32) -> Status {
  match code {
    1 => InvalidCommand
    2 => InvalidArgument
    3 => MethodNotFound
    4 => NotFound
    5 => NoData
    6 => PermissionDenied
    7 => Timeout
    8 => NotSupported
    9 => UnknownError
    10 => ConnectionFailed
    other => Other(other)
  }
}
