# Action log

- 2026-11-30: Plan approved: static MoonBit/JS UI served from the router, talking to `/ubus`.
- 2026-11-30: `git init`. Added the glossary (domain terms before code) and the rpcd ACL (it lists only the ubus methods the UI calls).
- 2026-11-30: Blocked: installing the MoonBit toolchain was denied by the permission system. Waiting for the user to install it.
- 2026-11-30: MoonBit installed by the user (moon 0.1.20261126, moonc v1.0.0-rc1).
- 2026-11-30: The user asked to start against OpenWrt in Docker instead of a real router. Added `dev/openwrt` (image `openwrt/rootfs:x86-64-24.10.8` + uhttpd, rpcd, luci-base, wireguard-tools).
- 2026-11-30: First boot broke Docker networking: netifd put `eth0` into `br-lan` and replaced its IP. Fix (cause, not a guard): a uci-defaults script makes `eth0` a separate `mgmt` interface with Docker's fixed IP. `br-lan` now uses veth ports `lan1..lan4` that stand in for DSA ports.
- 2026-11-30: Verified over HTTP on 127.0.0.1:8088: `session login`, `system board`, `luci-rpc getDHCPLeases` and `uci get network` all succeed, and `/eywrt/` is served from `dist/`.
- 2026-11-30: Added `moon.mod` (source `src/`, JS target) and rabbita. 0.11.4 failed because this toolchain rejects its legacy `moon.mod.json`; 0.17.2 is current and works.
- 2026-11-30: Hello page in `src/app`. The first version used `static_cell`, which is deprecated; it now uses a component returning `Val::constant(html)`. `moon check`: 0 warnings.
- 2026-11-30: `scripts/build.mbtx` builds release JS and assembles `dist/`. Found by testing outside the module: this moon version requires the `.mbtx` import block to be wrapped in `----` fences.
- 2026-11-30: Browser check (Chrome DevTools) of http://127.0.0.1:8088/eywrt/: heading and text render, `app.js` 200. A favicon 404 was fixed with an empty inline icon. Console now empty.
- 2026-11-30: Step 1, domain parsers, test-first. Wrote the public skeleton with `...` bodies, then black-box tests. Saw all 15 tests fail on the placeholder panic (the expected reason), then implemented `Mac`, `Ipv4`, `Cidr`, `VlanId`, `WgKey` and `Hostname`. Each type is constructible only through `parse` (fields are `priv` or read-only), so an invalid value can't exist past the boundary. 16/16 pass.
- 2026-11-30: There is no MoonBit mutation tool, so I built `scripts/mutate.mbtx`: hand-listed mutants applied one at a time, with the file restored through `errdefer` + `protect_from_cancel`. Result: 18/18 killed. Coverage of `src/domain` is 95/95 lines. The coverage tool's caret report can't parse `mac.mbt` (its parser lags the compiler), but the summary format works.
