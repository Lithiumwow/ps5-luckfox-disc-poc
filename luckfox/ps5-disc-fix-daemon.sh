#!/bin/sh
# Always-on: keep eth0 up and run fix-disc-drive --always-on (Andrew-dll / lzq style).
DIR=/opt/ps5-disc-fix
CONF="${DIR}/luckfox.conf"
[ -f "${CONF}" ] && . "${CONF}"

IFACE="${IFACE:-eth0}"
LINK_POLL="${LINK_POLL:-2}"
GUARD_POLL="${GUARD_POLL:-8}"
LOG="${LOG:-/oem/ps5-disc-fix.log}"
GUARD="${DIR}/eth0-ps5-guard.sh"

if [ -x "${GUARD}" ]; then
	while true; do
		"${GUARD}" 2>/dev/null
		sleep "${GUARD_POLL}"
	done &
fi

wait_link() {
	n=0
	while [ "$(cat "/sys/class/net/${IFACE}/carrier" 2>/dev/null)" != "1" ]; do
		n=$((n + 1))
		if [ $((n % 15)) -eq 0 ]; then
			echo "$(date -Iseconds 2>/dev/null || date) waiting for Ethernet link on ${IFACE} (carrier=0 — PS5 on + cable to Luckfox RJ45)" >>"${LOG}"
		fi
		sleep "${LINK_POLL}"
	done
	killall udhcpc 2>/dev/null || true
}

echo "$(date -Iseconds 2>/dev/null || date) always-on daemon start (iface=${IFACE})" >>"${LOG}"

while true; do
	wait_link
	echo "$(date -Iseconds 2>/dev/null || date) eth0 linked — starting always-on listener" >>"${LOG}"
	export ALWAYS_ON=1
	"${DIR}/run-disc-fix-luckfox.sh" >>"${LOG}" 2>&1
	rc=$?
	echo "$(date -Iseconds 2>/dev/null || date) listener exited rc=${rc}, restarting in 10s" >>"${LOG}"
	sleep 10
done