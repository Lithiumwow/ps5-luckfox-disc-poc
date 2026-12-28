#!/bin/sh
# PS5 standalone Ethernet on Luckfox Pico Plus (eth0 -> PS5)
DIR=/oem/ps5-disc-fix
CONF="${DIR}/luckfox.conf"
[ -f "${CONF}" ] && . "${CONF}"

IFACE="${IFACE:-eth0}"
PS5_IP="${PS5_IP:-10.77.0.2}"
HOST_IP="${HOST_IP:-10.77.0.1}"
FW="${FW:-auto}"
if [ -n "${FW_FALLBACK}" ]; then
	export BLUPOINT_FW_FALLBACK="${FW_FALLBACK}"
fi
export BLUPOINT_MAC_LOCK="${DIR}/ps5-mac.lock"
export BLUPOINT_FIRE_ON_RENEW="${FIRE_ON_RENEW:-1}"
PS5_MAC_TRIM="$(printf '%s' "${PS5_MAC:-}" | tr -d ' \t\r\n')"
SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS:-180}"
SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT:-20}"

export BLUPOINT_SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS}"
export BLUPOINT_SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT}"

"${DIR}/eth0-ps5-guard.sh" 2>/dev/null || true

ip link set "${IFACE}" up
ip -4 addr flush dev "${IFACE}" 2>/dev/null || true
ip -4 addr add "${HOST_IP}/24" dev "${IFACE}" 2>/dev/null || \
	ip -4 addr replace "${HOST_IP}/24" dev "${IFACE}"
# Do not flush link-local IPv6 here — prepare() adds fe80::1 for DHCPv6 / Blu-Point.

cd "${DIR}"
CHAIN="${CHAIN:-2}"
case "${CHAIN}" in
	1)
		MANIFEST_FILE="${MANIFEST_FILE:-payloads.manifest.pldmgr-only}"
		SKIP_DDD=1
		echo "Chain: Blu-Point Relapse -> Payload Manager (:9021) only [CHAIN=1]" >&2
		;;
	2|*)
		MANIFEST_FILE="${MANIFEST_FILE:-payloads.manifest.ddd-pldmgr}"
		SKIP_DDD=0
		echo "Chain: Blu-Point Relapse -> ps5-ddd-bypass.elf -> pldmgr [CHAIN=2]" >&2
		;;
esac

MAC_ARGS=
[ -n "${PS5_MAC_TRIM}" ] && MAC_ARGS="--mac ${PS5_MAC_TRIM}"
ALWAYS_ARGS=
if [ "${ALWAYS_ON}" = "1" ]; then
	ALWAYS_ARGS="--always-on --always-on-retry ${LOOP_SLEEP:-30} --always-on-cooldown 15"
	export BLUPOINT_SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS:-180}"
	export BLUPOINT_SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT:-20}"
fi
DDD_REPEAT="${DDD_REPEAT:-0}"
DELAY_MANIFEST="${DELAY_MANIFEST:-0}"
if [ "${SKIP_DDD}" = "0" ]; then
	DDD_REPEAT="${DDD_REPEAT:-1}"
	DELAY_MANIFEST="${DELAY_MANIFEST:-20}"
fi

SKIP_DDD_ARGS=
[ "${SKIP_DDD}" = "1" ] && SKIP_DDD_ARGS="--skip-ddd"

exec python3 -B "${DIR}/fix-disc-drive.py" \
  --iface "${IFACE}" \
  --ps5-ip "${PS5_IP}" \
  --firmware "${FW}" \
  --s2-wait "${S2_WAIT:-300}" \
  --manifest "${MANIFEST_FILE}" \
  --ddd-repeat "${DDD_REPEAT}" \
  --delay-manifest "${DELAY_MANIFEST}" \
  --no-prompt \
  ${SKIP_DDD_ARGS} \
  ${MAC_ARGS} \
  ${ALWAYS_ARGS} \
  "$@"