# Glossary

| Term | Meaning | OpenWrt source |
|---|---|---|
| Device | A client seen by the router, identified by its MAC address. | `luci-rpc getHostHints` |
| Lease | A dynamic DHCP address given to a Device. Read-only. | `luci-rpc getDHCPLeases` |
| Reservation | A fixed IPv4 address for one or more MAC addresses. A device keeps its current address until it renews its lease. | `dhcp` section type `host` with `mac` and `ip`; sections eywrt creates are named `eywrt_host_<mac>` |
| Block | A firewall rule that rejects everything a MAC sends through the router (all protocols, any zone to any zone). The device can still reach the router itself for DHCP and DNS. Allowing a device removes the rule. Only rules eywrt made are read or changed. | `firewall` section type `rule`, named `eywrt_block_<mac>` |
| Network | A logical L3 interface with a subnet. | `network` section type `interface` |
| Port | A physical switch port on the DSA bridge, for example `lan1`. | `network` section type `device`, option `ports` |
| PortMode | How a Port carries a VLAN: `Untagged`, `Tagged` or `Off`. A Port is untagged in at most one VLAN. | `bridge-vlan` `ports` suffix (`:u*`, `:t`) |
| Vlan | A VLAN id (1–4094) on the bridge, with the network that uses it. eywrt creates each VLAN as an isolated network: interface, DHCP pool, firewall zone with DHCP and DNS rules, forwarding to wan. The first VLAN turns filtering on and puts the LAN on VLAN 1, untagged on every port. | `bridge-vlan` `eywrt_vlan_<id>` + `interface` + `dhcp` `eywrt_dhcp_<name>` + `zone` `eywrt_zone_<name>` + `rule`s + `forwarding` |
| NetworkName | The name of a VLAN's network, also its firewall zone name: lower-case letter first, then a–z, 0–9, `_`, at most 11 characters. | `interface` section name |
| WgInterface | A WireGuard interface on the router: private key, listen port and addresses. | `network` `interface` with `proto=wireguard` |
| WgPeer | A remote WireGuard endpoint: public key and allowed IPs. | `network` section type `wireguard_<iface>` |
| Session | A rpcd login session. Every ubus call carries its id. It expires after 5 minutes without use, and logout destroys it. | `session login` / `session destroy` |
| Plan | The ordered list of UCI operations that changes the current state into the desired state. An empty Plan means nothing to do. | — |
| Write | One change to the router: stage the Plan in the session, apply with rollback, wait 4 s, then confirm, retrying every 2 s while the router cannot be reached. A confirmation that arrives proves the browser can still reach the router after the change took effect. Without one the router restores the previous configuration after 30 s. | `uci add/set/delete`, `uci apply`, `uci confirm` |
