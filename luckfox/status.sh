#!/bin/sh
# One-line state from the luckfox log (adb shell sh /opt/ps5-disc-fix/luckfox/status.sh)
LOG="${LOG:-/oem/ps5-disc-fix.log}"
[ -f "${LOG}" ] || { echo "NO_LOG"; exit 1; }
TAIL="$(tail -n 120 "${LOG}" 2>/dev/null)"
echo "${TAIL}" | grep -q '@@STATUS chain_complete\|discfix.progress.done' && {
	echo "COMPLETE — Relapse + DDD v1.1.1 + pldmgr; pairing UI should auto-dismiss (brief black screen). If modal remains, check log for old ~110872B DDD or press Cross."
	exit 0
}
echo "${TAIL}" | grep -q '@@STATUS jailbroken\|RELAPSE: DONE' && { echo "JAILBROKEN — sending ELFs (or check log if stuck)"; exit 0; }
echo "${TAIL}" | grep -q '@@STATUS renew_seen' && { echo "IN_PROGRESS — Renew/Rebind (test_connection mode only)"; exit 0; }
echo "${TAIL}" | grep -q '@@STATUS solicit_seen\|Solicit from' && { echo "IN_PROGRESS — exploit saw DHCPv6 Solicit"; exit 0; }
echo "${TAIL}" | grep -q 'discfix.progress.failed\|ASLR bypass failed' && { echo "FAILED — see tail of ${LOG}"; exit 1; }
echo "${TAIL}" | grep -q '@@STATUS waiting_dhcpv6\|waiting for PS5 Solicit' && {
	echo "WAITING — need fresh DHCPv6: power-cycle PS5 (listener already up) or disconnect/reconnect wired in Network settings"
	exit 0
}
echo "UNKNOWN — tail ${LOG}"
exit 0