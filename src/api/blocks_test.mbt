///|
fn mac(text : String) -> @domain.Mac raise {
  @domain.Mac::parse(text)
}

///|
test "block adds one reject rule for everything the device forwards" {
  let after = @api.block([], mac("02:E4:00:00:00:03"), name="living-room-tv")
  assert_eq(after, [
    {
      config: "firewall",
      name: "eywrt_block_02e400000003",
      kind: "rule",
      options: {
        "name": Text("eywrt: block living-room-tv"),
        "src": Text("*"),
        "dest": Text("*"),
        "src_mac": Text("02:e4:00:00:00:03"),
        // fw4 matches only TCP and UDP unless told otherwise.
        "proto": Text("all"),
        "target": Text("REJECT"),
      },
    },
  ])
  assert_true(@api.is_blocked(after, mac("02:e4:00:00:00:03")))
  assert_false(@api.is_blocked(after, mac("02:e4:00:00:00:04")))
}

///|
test "block without a name names the rule after the mac" {
  let after = @api.block([], mac("02:e4:00:00:00:04"))
  assert_eq(
    after[0].options.get("name"),
    Some(Text("eywrt: block 02:e4:00:00:00:04")),
  )
}

///|
test "blocking twice plans nothing the second time" {
  let once = @api.block([], mac("02:e4:00:00:00:03"), name="tv")
  assert_eq(
    @uci.plan(once, @api.block(once, mac("02:e4:00:00:00:03"), name="tv")),
    [],
  )
}

///|
test "unblock removes only that device's rule" {
  let a = @api.block([], mac("02:e4:00:00:00:03"))
  let both = @api.block(a, mac("02:e4:00:00:00:04"))
  assert_eq(@api.unblock(both, mac("02:e4:00:00:00:04")), a)
  assert_eq(@api.unblock(a, mac("02:e4:00:00:00:09")), a)
}

///|
test "disabled or foreign rules do not count as a block" {
  let rule = @api.block([], mac("02:e4:00:00:00:03"))[0]
  let options = rule.options.copy()
  options["enabled"] = Text("0")
  let disabled = { ..rule, options, }
  assert_false(@api.is_blocked([disabled], mac("02:e4:00:00:00:03")))
  // A LuCI rule that happens to match the MAC is not eywrt's to change.
  let foreign = { ..rule, name: "cfg0a1b2c", }
  assert_false(@api.is_blocked([foreign], mac("02:e4:00:00:00:03")))
  // Same name in another config.
  let elsewhere = { ..rule, config: "dhcp", }
  assert_false(@api.is_blocked([elsewhere], mac("02:e4:00:00:00:03")))
}

///|
test "blocked macs lists every device eywrt blocks" {
  let config = @api.block(
    @api.block([], mac("02:e4:00:00:00:04")),
    mac("aa:bb:cc:00:11:22"),
  )
  inspect(
    @api.blocked_macs(config).map(m => "\{m}").join(" "),
    content="02:e4:00:00:00:04 aa:bb:cc:00:11:22",
  )
}

///|
test "a section of another type with the block's name is not a block" {
  let rule = @api.block([], mac("02:e4:00:00:00:03"))[0]
  assert_false(
    @api.is_blocked([{ ..rule, kind: "redirect", }], mac("02:e4:00:00:00:03")),
  )
}

///|
test "blocking a device that already has its rule keeps one rule" {
  let m = mac("02:e4:00:00:00:03")
  assert_eq(
    @api.block(@api.block([], m, name="old"), m, name="new").length(),
    1,
  )
}

///|
test "unblock leaves a section of the same name in another config" {
  let m = mac("02:e4:00:00:00:03")
  let rule = @api.block([], m)[0]
  let elsewhere = { ..rule, config: "dhcp", }
  assert_eq(@api.unblock([rule, elsewhere], m), [elsewhere])
}
