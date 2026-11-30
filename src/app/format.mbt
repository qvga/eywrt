///|
/// Remaining lease time for people: "11 h 59 min", "5 min", "under 1 min".
fn format_lease(expires_in : Int32?) -> String {
  match expires_in {
    None => "does not expire"
    Some(seconds) if seconds < 60 => "under 1 min"
    Some(seconds) if seconds < 3600 => "\{seconds / 60} min"
    Some(seconds) => "\{seconds / 3600} h \{seconds % 3600 / 60} min"
  }
}
