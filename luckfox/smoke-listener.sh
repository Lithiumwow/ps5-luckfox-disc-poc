#!/bin/sh
LOG=/oem/ps5-disc-fix.log
FAIL=0
_SLICE=/tmp/ps5-disc-fix-smoke.tail

_line="$(grep -n '^=== deploy' "${LOG}" 2>/dev/null | tail -1 | cut -d: -f1)"
if [ -n "${_line}" ]; then
	tail -n +"${_line}" "${LOG}" >"${_SLICE}" 2>/dev/null
else
	tail -40 "${LOG}" >"${_SLICE}" 2>/dev/null
fi

# Firmware UDP discovery + ARP can take ~30–60s with PS5 off (FW_FALLBACK path).
sleep 45
_count() {
	_n="$(ps w 2>/dev/null | grep "$1" | grep -v grep | wc -l)"
	printf '%s' "${_n:-0}" | tr -d ' \t\r\n'
}
_py="$(_count '[p]ython.*fix-disc-drive.py')"
_dm="$(_count ps5-disc-fix-da)"
[ "${_py}" -le 1 ] || { echo "[FAIL] ${_py} fix-disc-drive.py processes"; FAIL=$((FAIL + 1)); }
[ "${_dm}" -le 1 ] || { echo "[FAIL] ${_dm} daemon processes"; FAIL=$((FAIL + 1)); }

if grep -q Killed "${_SLICE}" 2>/dev/null; then
	echo "[FAIL] Killed in log since deploy"
	FAIL=$((FAIL + 1))
fi
if grep -q 'another listener is already running' "${_SLICE}" 2>/dev/null; then
	echo "[FAIL] duplicate listener message since deploy"
	FAIL=$((FAIL + 1))
fi
_armed=0
for _st in '@@STATUS waiting_dhcpv6' '@@STATUS no_carrier' '@@STATUS firmware_fallback' '@@STATUS firmware_detected'; do
	if grep -q "${_st}" "${_SLICE}" 2>/dev/null; then
		_armed=1
		break
	fi
done
if [ "${_armed}" -eq 0 ]; then
	echo "[FAIL] listener not armed (no waiting_dhcpv6/firmware_fallback/no_carrier since deploy)"
	FAIL=$((FAIL + 1))
fi
_py2="$(_count '[p]ython.*fix-disc-drive.py')"
if [ "${_py2}" -eq 0 ]; then
	echo "[FAIL] python listener died during smoke (Luckfox OOM — reboot board, re-run push)"
	FAIL=$((FAIL + 1))
fi
if [ "$FAIL" -gt 0 ]; then
	echo "smoke-listener: FAIL ($FAIL)"
	exit 1
fi
echo "smoke-listener: OK"
exit 0