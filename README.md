# eywrt

A small web UI for OpenWrt that manages devices, VLANs and WireGuard. It is written in MoonBit and compiled to JS. The built files are served from the router at `/eywrt/` and call the router's own `/ubus` JSON-RPC API.

## Local OpenWrt for development

```sh
cd dev/openwrt && docker compose up -d --build
```

- UI: http://127.0.0.1:8088/eywrt/ (serves `dist/`)
- ubus: http://127.0.0.1:8088/ubus
- LuCI-free; login `root` / `eywrt-dev` (dev only)

The container has no real switch. `br-lan` uses veth ports `lan1`–`lan4` in place of DSA ports. Docker's `eth0` is kept as a separate `mgmt` interface.
