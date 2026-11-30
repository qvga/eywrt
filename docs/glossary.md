# Glossary

| Term | Meaning | OpenWrt source |
|---|---|---|
| Device | A client seen by the router, identified by its MAC address. | `luci-rpc getHostHints` |
| Lease | A dynamic DHCP address given to a Device. Read-only. | `luci-rpc getDHCPLeases` |
| Reservation | A fixed IP and hostname for a MAC. | `dhcp` section type `host` |
| Block | A firewall rule that rejects all traffic from a MAC. Allowing a device removes the rule. | `firewall` section type `rule`, named `eywrt_block_<mac>` |
| Network | A logical L3 interface with a subnet. | `network` section type `interface` |
| Port | A physical switch port on the DSA bridge, for example `lan1`. | `network` section type `device`, option `ports` |
| PortMode | How a Port carries a VLAN: `Untagged`, `Tagged` or `Off`. A Port is untagged in at most one VLAN. | `bridge-vlan` `ports` suffix (`:u*`, `:t`) |
| Vlan | A VLAN id (1–4094) on `br-lan`, together with its Network, DHCP pool and firewall zone. | `bridge-vlan` + `interface` + `dhcp` + `zone` |
| WgInterface | A WireGuard interface on the router: private key, listen port and addresses. | `network` `interface` with `proto=wireguard` |
| WgPeer | A remote WireGuard endpoint: public key and allowed IPs. | `network` section type `wireguard_<iface>` |
| Session | A rpcd login session. Every ubus call carries its id. It expires after 5 minutes without use, and logout destroys it. | `session login` / `session destroy` |
| Plan | The ordered list of UCI operations that changes the current state into the desired state. An empty Plan means nothing to do. | — |
