# eywrt

A small web UI for one OpenWrt router: devices, address reservations, blocking, and VLANs. It is written in MoonBit and compiled to JavaScript. The built files are static and are served by the router itself at `/eywrt/`; the page talks to the router's own `/ubus` JSON-RPC API. There is no daemon on the router and no external asset.

![Devices and VLANs on a desktop](docs/screenshots/dashboard.png)

| Login | Phone |
|---|---|
| ![Login](docs/screenshots/login.png) | ![Device list on a phone](docs/screenshots/phone.png) |

The screenshots show the development container with four simulated clients (see below).

## What it does

- **Devices:** every client with a DHCP lease: name, IPv4 and MAC address, remaining lease time.
- **Reservations:** pin a device to the address it has now, or remove a reservation. Reservations made in LuCI are shown too, including ones for devices that are not connected.
- **Block / allow:** a blocked device can still get an address and DNS from the router, but nothing it sends goes through the router (all protocols).
- **VLANs** (DSA routers, OpenWrt 23.05+): create a VLAN as its own network with its own subnet, DHCP range (.100–.249) and firewall zone. Devices on it reach the internet but not the LAN. Set each port to off, untagged or tagged per VLAN. The first VLAN turns VLAN filtering on and moves the LAN to VLAN 1 on every port. Only VLANs eywrt created can be deleted.

Every change goes the same way: the operations are staged, applied with the router's rollback, and confirmed only once the browser can still reach the router 4 seconds later. If the browser cannot reach it, the router restores the previous configuration by itself after 30 seconds.

Not built yet: WireGuard, staying logged in across a page reload, a deploy script, choosing a different address for a reservation, Wi-Fi networks.

## Install on a router (by hand)

There is no deploy script yet. Build first (see below), then copy the files and the rpcd ACL:

```sh
scp dist/* root@192.168.1.1:/www/eywrt/
scp router/acl.d/eywrt.json root@192.168.1.1:/usr/share/rpcd/acl.d/
```

Open `http://192.168.1.1/eywrt/` and log in with the router's root password. Only the dev container has been tested so far, not a real router.

## Build and test

Requires [MoonBit](https://www.moonbitlang.com/download/).

```sh
moon run scripts/build.mbtx   # release JS build, then assembles dist/
moon test                     # unit tests
moon run scripts/mutate.mbtx  # mutation check: each listed code change must make a test fail
```

## Local OpenWrt for development

```sh
cd dev/openwrt && docker compose up -d --build
docker exec eywrt-openwrt eywrt-fake-clients   # four DHCP clients on lan1–lan4
```

- UI: http://127.0.0.1:8088/eywrt/ (serves `dist/`), login `root` / `eywrt-dev` (dev only)
- The container has no real switch: `br-lan` uses veth ports `lan1`–`lan4`, and Docker's `eth0` is a separate `mgmt` interface.
- A network reload recreates the veth ports. Run `eywrt-fake-clients` again afterwards; it renews the same leases.

## Layout

- `src/domain`: value types parsed at the boundary (MAC, IPv4, CIDR, VLAN id, network name, …)
- `src/ubus`: JSON-RPC requests and replies
- `src/uci`: config sections and `plan(current, desired)`, the list of operations between two states
- `src/api`: devices, reservations, blocks and VLANs as pure functions over the config
- `src/app`: the rabbita UI
- `docs/glossary.md`: the domain terms; `docs/log.md`: what was done and why
