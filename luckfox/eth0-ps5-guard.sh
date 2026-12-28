#!/bin/sh
# Keep Luckfox eth0 in PS5 disc-fix mode (factory RkLunch/rkipc spawns udhcpc).
CONF=/oem/ps5-disc-fix/luckfox.conf
[ -f "${CONF}" ] && . "${CONF}"
IFACE="${IFACE:-eth0}"
HOST_IP="${HOST_IP:-10.77.0.1}"

if [ ! -f /proc/sys/net/ipv6/conf/"${IFACE}"/accept_ra ] && [ -f /oem/usr/ko/ipv6.ko ]; then
	insmod /oem/usr/ko/ipv6.ko 2>/dev/null || true
fi
if [ -f /proc/sys/net/ipv6/conf/"${IFACE}"/accept_dad ]; then
	echo 0 > /proc/sys/net/ipv6/conf/"${IFACE}"/accept_dad 2>/dev/null || true
fi
if [ -f /proc/net/if_inet6 ]; then
	if ip -6 addr show dev "${IFACE}" 2>/dev/null | grep -q 'fe80::1.*tentative'; then
		ip -6 addr del fe80::1/64 dev "${IFACE}" 2>/dev/null || true
	fi
	if ! ip -6 addr show dev "${IFACE}" 2>/dev/null | grep -q 'fe80::1/'; then
		ip -6 addr add fe80::1/64 dev "${IFACE}" scope link nodad 2>/dev/null || true
	fi
fi

killall udhcpc 2>/dev/null || true
# Factory RkLunch post_chk starts udhcpc on eth0 — that drops static 10.77.0.1 and flaps the PS5 LAN UI.
ip link set "${IFACE}" up 2>/dev/null || true
ip link set "${IFACE}" autoneg on 2>/dev/null || true
ip -4 addr show dev "${IFACE}" 2>/dev/null | grep -q "${HOST_IP}/" || \
	ip -4 addr replace "${HOST_IP}/24" dev "${IFACE}" 2>/dev/null || \
	ip -4 addr add "${HOST_IP}/24" dev "${IFACE}" 2>/dev/null || true