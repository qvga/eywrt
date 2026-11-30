///|
/// ubus status codes (libubus `enum ubus_msg_status`), returned as the first
/// element of a JSON-RPC `result`.
#derive(Debug, Eq)
pub(all) enum Status {
  InvalidCommand
  InvalidArgument
  MethodNotFound
  NotFound
  NoData
  PermissionDenied
  Timeout
  NotSupported
  UnknownError
  ConnectionFailed
  Other(Int32)
}

///|
/// Why a ubus call over HTTP did not return data.
#derive(Debug, Eq)
pub(all) suberror UbusError {
  /// JSON-RPC -32002. The session is unknown or expired, or the ACL forbids
  /// the call. The fix is the same: log in again.
  AccessDenied
  /// The call reached ubus and returned a non-zero status.
  CallFailed(Status)
  /// Any other JSON-RPC error, for example -32000 "Object not found".
  RpcError(code~ : Int32, message~ : String)
  /// The reply is not a JSON-RPC reply we understand.
  Malformed(String)
}
