# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

One person: the owner and administrator of a home OpenWrt router, a software developer. They use eywrt at a desktop or laptop most of the time. A phone must work but is secondary. Nobody else uses it.

## Product Purpose

eywrt is a small web UI for one OpenWrt router. It covers three jobs that LuCI makes long: managing devices, VLANs and WireGuard. Success means each job takes fewer steps than in LuCI and never leaves the router unreachable.

## Positioning

The UI is static files served by the router itself and talks to the router's own `/ubus` API. There is no daemon, no cloud service and no external asset. Every change is applied with the router's rollback: if the browser cannot confirm it, the router restores the previous configuration.

## Operating Context

- Opened in a browser on the home network at `http://<router>/eywrt/`.
- Used for short admin sessions: look up a device, reserve its address, later assign VLANs and WireGuard peers.
- The data is technical and exact: MAC addresses, IPv4 addresses, lease times, UCI section names.

## Capabilities and Constraints

- Built today: login and logout; device list (name, IPv4, MAC, lease time); address reservations (reserve, remove, existing and offline ones shown).
- Planned, not built: block/allow per device, VLANs, WireGuard.
- Written in MoonBit, compiled to JS, rendered with rabbita. CSS lives in `web/index.html`.
- No external fonts, scripts or images: the router may have no internet access.
- Target OpenWrt 23.05+/24.10 with DSA.
- Domain terms are defined in `docs/glossary.md` and are used the same way in the UI.

## Brand Commitments

- Name: eywrt.
- Visual brief from the owner: "beautiful, techy and nerdy and 1337".
- The nerdiness is in the look only. Labels, buttons and messages stay plain English.
- Dark theme only.

## Evidence on Hand

- Real data from a development OpenWrt container (`dev/openwrt`), including four simulated DHCP clients.
- No logo or other brand assets exist.

## Product Principles

1. Exact values are the content: addresses and names must be easy to read and compare.
2. A change is safe or it is not made: writes go through stage, apply with rollback, confirm.
3. Show what the router has, not what the page remembers.
4. Fewer steps than LuCI for the three jobs, and nothing else.
