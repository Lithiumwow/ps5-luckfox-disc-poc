#!/bin/sh
# Single long-lived listener (Python --always-on retries internally). No respawn loop here.
DIR=/oem/ps5-disc-fix
CONF="${DIR}/luckfox.conf"
[ -f "${CONF}" ] && . "${CONF}"

LOG="${LOG:-/oem/ps5-disc-fix.log}"
GUARD="${DIR}/eth0-ps5-guard.sh"
RUN="${DIR}/run-disc-fix-luckfox.sh"
SINGLETON=/var/run/ps5-disc-fix.singleton
MAC_LOCK="${DIR}/ps5-mac.lock"

mkdir -p /var/run
if ! mkdir "${SINGLETON}" 2>/dev/null; then
	_opid="$(cat "${SINGLETON}/pid" 2>/dev/null)"
	if [ -n "${_opid}" ] && kill -0 "${_opid}" 2>/dev/null; then
		exit 0
	fi
	rm -rf "${SINGLETON}"
	mkdir "${SINGLETON}" 2>/dev/null || exit 0
fi
echo $$ >"${SINGLETON}/pid"
_cleanup() { rm -rf "${SINGLETON}"; }
trap '_cleanup' INT TERM

[ -x "${DIR}/prepare-low-mem.sh" ] && sh "${DIR}/prepare-low-mem.sh" 2>/dev/null || true
[ -x "${GUARD}" ] && "${GUARD}" 2>/dev/null || true
killall udhcpc 2>/dev/null || true

echo "$(date -Iseconds 2>/dev/null || date) listener supervisor start" >>"${LOG}"
export ALWAYS_ON=1
if [ -s "${MAC_LOCK}" ] || [ -n "${PS5_MAC:-}" ]; then
	export BLUPOINT_LISTEN_WITHOUT_LINK=1
fi
trap - INT TERM
exec sh "${RUN}" >>"${LOG}" 2>&1