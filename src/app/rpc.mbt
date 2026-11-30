///|
/// POST one JSON-RPC request to the router's ubus endpoint (same origin).
fn post(body : Json, reply : @cmd.Emit[Result[String, Error]]) -> @cmd.Cmd {
  @http.post("/ubus").with_json(body).expect_text(reply)
}

///|
/// Parses the text of an HTTP reply; raises the HTTP error if there was one.
fn[T] decode(
  reply : Result[String, Error],
  parse : (String) -> T raise,
) -> T raise {
  match reply {
    Ok(text) => parse(text)
    Err(err) => raise err
  }
}

///|
/// A sentence for the user.
fn describe(err : Error) -> String {
  match err {
    @ubus.AccessDenied => "Your session has expired. Log in again."
    @ubus.CallFailed(status) =>
      "The router rejected the request (\{Repr(status)})."
    @ubus.RpcError(code~, message~) => "Router error \{code}: \{message}."
    @ubus.Malformed(detail) => "Unexpected reply from the router: \{detail}."
    other => "Cannot reach the router: \{other}."
  }
}
