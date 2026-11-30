# Action log

- 2026-11-30: Plan approved: static MoonBit/JS UI served from the router, talking to `/ubus`.
- 2026-11-30: `git init`. Added the glossary (domain terms before code) and the rpcd ACL (it lists only the ubus methods the UI calls).
- 2026-11-30: Blocked: installing the MoonBit toolchain was denied by the permission system. Waiting for the user to install it.
- 2026-11-30: MoonBit installed by the user (moon 0.1.20261126, moonc v1.0.0-rc1).
- 2026-11-30: The user asked to start against OpenWrt in Docker instead of a real router. Added `dev/openwrt` (image `openwrt/rootfs:x86-64-24.10.8` + uhttpd, rpcd, luci-base, wireguard-tools).
- 2026-11-30: First boot broke Docker networking: netifd put `eth0` into `br-lan` and replaced its IP. Fix (cause, not a guard): a uci-defaults script makes `eth0` a separate `mgmt` interface with Docker's fixed IP. `br-lan` now uses veth ports `lan1..lan4` that stand in for DSA ports.
- 2026-11-30: Verified over HTTP on 127.0.0.1:8088: `session login`, `system board`, `luci-rpc getDHCPLeases` and `uci get network` all succeed, and `/eywrt/` is served from `dist/`.
