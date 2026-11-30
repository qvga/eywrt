///|
/// Runs code that is expected to raise a UbusError and returns the error.
fn[T] failure(run : () -> T raise @ubus.UbusError) -> @ubus.UbusError raise {
  try run() catch {
    err => err
  } noraise {
    _ => fail("expected a UbusError")
  }
}

///|
/// A `session login` reply as rpcd sends it (acls shortened).
let login_ok : String =
  #|{"jsonrpc":"2.0","id":1,"result":[0,{"ubus_rpc_session":"5f2dd1e9f6941a431275459678af32aa","timeout":300,"expires":300,"acls":{},"data":{"username":"root"}}]}
