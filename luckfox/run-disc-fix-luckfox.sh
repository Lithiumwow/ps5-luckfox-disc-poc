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
INJECT_MODE_RAW="$(printf '%s' "${INJECT_MODE:-auto}" | tr '[:upper:]' '[:lower:]' | tr -d ' \t\r\n')"
case "${INJECT_MODE_RAW}" in
	test|test_connection|2) export BLUPOINT_INJECT_MODE=test_connection ;;
	*) export BLUPOINT_INJECT_MODE=auto ;;
esac
INJECT_ARGS="--inject-mode ${BLUPOINT_INJECT_MODE}"
PS5_MAC_TRIM="$(printf '%s' "${PS5_MAC:-}" | tr -d ' \t\r\n')"
if [ -z "${PS5_MAC_TRIM}" ] && [ -s "${BLUPOINT_MAC_LOCK}" ]; then
	PS5_MAC_TRIM="$(tr -d ' \t\r\n' < "${BLUPOINT_MAC_LOCK}")"
fi
if [ -s "${BLUPOINT_MAC_LOCK}" ] || [ -n "${PS5_MAC_TRIM}" ]; then
	export BLUPOINT_LISTEN_WITHOUT_LINK=1
fi
SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS:-180}"
SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT:-20}"

export BLUPOINT_SOLICIT_ATTEMPTS="${SOLICIT_ATTEMPTS}"
export BLUPOINT_SOLICIT_TIMEOUT="${SOLICIT_TIMEOUT}"

"${DIR}/eth0-ps5-guard.sh" 2>/dev/null || true

ip link set "${IFACE}" up
# Never flush eth0 here — brief loss of 10.77.0.1 makes the PS5 report "LAN disconnected".
ip -4 addr replace "${HOST_IP}/24" dev "${IFACE}" 2>/dev/null || \
	ip -4 addr add "${HOST_IP}/24" dev "${IFACE}" 2>/dev/null || true
killall udhcpc 2>/dev/null || true
# Do not flush link-local IPv6 here — prepare() adds fe80::1 for DHCPv6 / Blu-Point.

cd "${DIR}"
# Luckfox Pico: two python3 processes OOM-kill the listener; run exploit in-process.
export BLUPOINT_INPROC_EXPLOIT=1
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

if ps w 2>/dev/null | grep '[p]ython' | grep -q 'fix-disc-drive.py'; then
	echo "$(date -Iseconds 2>/dev/null || date) fix-disc-drive.py already running — skip second listener" >&2
	exit 0
fi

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
  ${INJECT_ARGS} \
  ${ALWAYS_ARGS} \
  "$@"