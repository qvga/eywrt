# eywrt

A small web UI for OpenWrt that manages devices, VLANs and WireGuard. It is written in MoonBit and compiled to JS. The built files are served from the router at `/eywrt/` and call the router's own `/ubus` JSON-RPC API.

## Local OpenWrt for development

```sh
cd dev/openwrt && docker compose up -d --build
```

- UI: http://127.0.0.1:8088/eywrt/ (serves `dist/`)
- ubus: http://127.0.0.1:8088/ubus
- Login `root` / `eywrt-dev` (dev only)

Simulated clients (four DHCP leases on `lan1`–`lan4`; repeat after each container start):

```sh
docker exec eywrt-openwrt eywrt-fake-clients
```

The container has no real switch. `br-lan` uses veth ports `lan1`–`lan4` in place of DSA ports. Docker's `eth0` is kept as a separate `mgmt` interface.

## Build

Requires [MoonBit](https://www.moonbitlang.com/download/).

```sh
moon run scripts/build.mbtx   # release JS build, then copies web/index.html + app.js into dist/
moon test                     # unit tests
moon run scripts/mutate.mbtx  # mutation check: each listed code change must make a test fail
```

With the dev container running, open http://127.0.0.1:8088/eywrt/.
