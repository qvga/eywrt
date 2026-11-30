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

///|
/// What a list of addresses covers: how many entries, from which address to
/// which, and how many of them are reserved.
fn summary_line(addresses : Array[@domain.Ipv4], reserved : Int32) -> String {
  let count = if addresses.length() == 1 {
    "1 entry"
  } else {
    "\{addresses.length()} entries"
  }
  let sorted = addresses.copy()
  sorted.sort()
  let parts = match sorted {
    [] => [count]
    [only] => [count, "\{only}"]
    [first, .., last] => [count, "\{first} – \{last}"]
  }
  parts.push("\{reserved} reserved")
  parts.join(" · ")
}
