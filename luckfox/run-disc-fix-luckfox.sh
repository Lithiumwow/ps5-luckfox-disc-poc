#!/bin/sh
# PS5 standalone Ethernet on Luckfox Pico Plus (eth0 -> PS5)
DIR=/oem/ps5-disc-fix
CONF="${DIR}/luckfox.conf"
[ -f "${CONF}" ] && . "${CONF}"

IFACE="${IFACE:-eth0}"
PS5_IP="${PS5_IP:-10.77.0.2}"
HOST_IP="${HOST_IP:-10.77.0.1}"
FW="${FW:-auto}"
FW_FALLBACK="${FW_FALLBACK:-9.60}"
export BLUPOINT_FW_FALLBACK="${FW_FALLBACK}"
MAC="${PS5_MAC:-${MAC:-}}"
SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS:-180}"
SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT:-20}"

export BLUPOINT_SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS}"
export BLUPOINT_SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT}"

"${DIR}/eth0-ps5-guard.sh" 2>/dev/null || true

ip link set "${IFACE}" up
ip -4 addr flush dev "${IFACE}" 2>/dev/null || true
ip -4 addr add "${HOST_IP}/24" dev "${IFACE}" 2>/dev/null || \
	ip -4 addr replace "${HOST_IP}/24" dev "${IFACE}"
ip -6 addr flush dev "${IFACE}" scope link 2>/dev/null || true

neigh_mac() {
	ip neigh show "${PS5_IP}" 2>/dev/null | sed -n 's/.*lladdr \([0-9a-f:]\{2\}\(:[0-9a-f:]\{2\}\)\{5\}\).*/\1/p' | head -1
}

ALWAYS_ON="${ALWAYS_ON:-1}"

if [ -z "${MAC}" ] && [ "${ALWAYS_ON}" != "1" ]; then
	i=0
	while [ "${i}" -lt 40 ]; do
		ping -c1 -W2 "${PS5_IP}" >/dev/null 2>&1
		MAC="$(neigh_mac)"
		if [ -n "${MAC}" ]; then
			break
		fi
		i=$((i + 1))
		sleep 3
	done
fi
if [ -z "${MAC}" ] && [ "${ALWAYS_ON}" != "1" ]; then
	echo "Could not resolve PS5 MAC for ${PS5_IP} (is the console on and wired to eth0?)" >&2
	exit 1
fi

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
[ -n "${MAC}" ] && MAC_ARGS="--mac ${MAC}"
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