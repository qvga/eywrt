///|
/// Runs a parser that is expected to reject its input and returns the error.
fn[T] rejected(
  parse : () -> T raise @domain.ParseError,
) -> @domain.ParseError raise {
  try parse() catch {
    err => err
  } noraise {
    _ => fail("expected the input to be rejected")
  }
}
