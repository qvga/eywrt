# Local OpenWrt for developing eywrt. It is not a router: there are no real
# switch ports, but UCI, ubus, rpcd and uhttpd behave like on real hardware.
FROM openwrt/rootfs:x86-64-24.10.8

# opkg needs /var/lock; the rootfs image ships without it.
RUN mkdir -p /var/lock \
 && opkg update \
 && opkg install uhttpd uhttpd-mod-ubus rpcd rpcd-mod-luci luci-base wireguard-tools \
 && rm -rf /var/opkg-lists

# Dev-only root password. Never reuse it on a real router.
RUN printf 'eywrt-dev\neywrt-dev\n' | passwd root

# procd starts dnsmasq inside ujail, which needs namespaces Docker does not
# grant, so dnsmasq crash-loops. Without the ujail binary procd runs it unjailed.
RUN mv /sbin/ujail /sbin/ujail.disabled

COPY dev/openwrt/eywrt-fake-clients /usr/sbin/eywrt-fake-clients
COPY router/acl.d/eywrt.json /usr/share/rpcd/acl.d/eywrt.json
COPY dev/openwrt/99-eywrt-dev /etc/uci-defaults/99-eywrt-dev

EXPOSE 80
CMD ["/sbin/init"]
