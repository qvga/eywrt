///|
let laptop : @uci.Section = host("eywrt_host_02e400000001", {
  "mac": "02:e4:00:00:00:01",
  "ip": "192.168.1.50",
  "name": "laptop",
})

///|
let printer : @uci.Section = host("cfg04fe63", {
  "mac": "02:e4:00:00:00:02",
  "ip": "192.168.1.60",
})

///|
test "plan is empty when nothing differs" {
  assert_eq(@uci.plan([], []), [])
  assert_eq(@uci.plan([laptop, printer], [laptop, printer]), [])
  // Section order and option order are not differences.
  let reordered = host("eywrt_host_02e400000001", {
    "name": "laptop",
    "ip": "192.168.1.50",
    "mac": "02:e4:00:00:00:01",
  })
  assert_eq(@uci.plan([laptop, printer], [printer, reordered]), [])
}

///|
test "new section is added" {
  assert_eq(@uci.plan([printer], [printer, laptop]), [Add(laptop)])
}

///|
test "missing section is deleted" {
  assert_eq(@uci.plan([laptop, printer], [laptop]), [
    Delete(config="dhcp", section="cfg04fe63"),
  ])
}

///|
test "changed and new options are set, others are left alone" {
  let desired = host("eywrt_host_02e400000001", {
    "mac": "02:e4:00:00:00:01",
    "ip": "192.168.1.51",
    "name": "laptop",
    "dns": "1",
  })
  assert_eq(@uci.plan([laptop], [desired]), [
    Set(config="dhcp", section="eywrt_host_02e400000001", values={
      "ip": Text("192.168.1.51"),
      "dns": Text("1"),
    }),
  ])
}

///|
test "options that are no longer wanted are unset" {
  let desired = host("eywrt_host_02e400000001", {
    "mac": "02:e4:00:00:00:01",
    "ip": "192.168.1.50",
  })
  assert_eq(@uci.plan([laptop], [desired]), [
    Unset(config="dhcp", section="eywrt_host_02e400000001", options=["name"]),
  ])
}

///|
test "same name in another config is another section" {
  let rule : @uci.Section = { ..laptop, config: "firewall", kind: "rule", }
  assert_eq(@uci.plan([laptop], [laptop, rule]), [Add(rule)])
  assert_eq(@uci.plan([laptop, rule], [rule]), [
    Delete(config="dhcp", section="eywrt_host_02e400000001"),
  ])
}

///|
test "section whose type changed is replaced" {
  let as_domain : @uci.Section = { ..laptop, kind: "domain", }
  assert_eq(@uci.plan([laptop], [as_domain]), [
    Delete(config="dhcp", section="eywrt_host_02e400000001"),
    Add(as_domain),
  ])
}

///|
test "applying a plan and planning again gives an empty plan" {
  // After the router applied `plan(current, desired)`, current equals desired.
  let desired = [laptop]
  assert_true(@uci.plan([printer], desired).length() > 0)
  assert_eq(@uci.plan(desired, desired), [])
}
