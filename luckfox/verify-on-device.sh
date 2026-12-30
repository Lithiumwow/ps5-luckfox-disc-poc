#!/bin/sh
# Run on Luckfox (root). Exit 0 only if all REQUIRED checks pass.
# Usage: adb shell 'sh /oem/ps5-disc-fix/verify-on-device.sh'
set -e
DIR=/oem/ps5-disc-fix
FAIL=0
WARN=0
# Expected DDD from luckfox/upstream.lock.json when present; else v1.1.1+ size hint.
DDD_EXPECT_BYTES=135992
DDD_EXPECT_SHA=""
LOCK="${DIR}/upstream.lock.json"
[ -f "${LOCK}" ] || LOCK="${DIR}/luckfox/upstream.lock.json"
_ddd_tag=""

ok() { echo "[PASS] $1"; }
bad() { echo "[FAIL] $1"; FAIL=$((FAIL + 1)); }
warn() { echo "[WARN] $1"; WARN=$((WARN + 1)); }

# BusyBox: grep -c exits 1 on zero matches — never use $(grep -c ...) || echo 0 (yields "0\n0").
trim_n() { printf '%s' "$1" | tr -d ' \t\r\n'; }
ps_count() {
	_pat="$1"
	_n="$(ps w 2>/dev/null | grep "$_pat" | grep -v grep | wc -l)"
	trim_n "${_n:-0}"
}
log_count() {
	_pat="$1"
	_file="$2"
	_n=0
	if [ -f "${_file}" ]; then
		_n="$(grep -c "$_pat" "${_file}" 2>/dev/null || true)"
	fi
	trim_n "${_n:-0}"
}

conf_val() {
	_grep="$(grep -E "^${1}=" "${DIR}/luckfox.conf" 2>/dev/null | head -1 || true)"
	_val="${_grep#*=}"
	printf '%s' "${_val}" | tr -d '\r'
}

echo "=== PS5 disc-fix on-device preflight ==="

for f in \
	"${DIR}/fix-disc-drive.py" \
	"${DIR}/blu-point/exploit.py" \
	"${DIR}/ps5-ddd-bypass/ps5-ddd-bypass.elf" \
	"${DIR}/payloads/pldmgr.elf" \
	"${DIR}/payloads.manifest.ddd-pldmgr" \
	"${DIR}/run-disc-fix-luckfox.sh" \
	"${DIR}/ps5-disc-fix-daemon.sh" \
	"${DIR}/luckfox.conf"
do
	if [ -f "$f" ]; then ok "present $f"; else bad "missing $f"; fi
done

bytes="$(trim_n "$(wc -c < "${DIR}/fix-disc-drive.py" 2>/dev/null || echo 0)")"
if [ "$bytes" -gt 30000 ]; then
	ok "fix-disc-drive.py size=${bytes}"
else
	bad "fix-disc-drive.py truncated or stale (${bytes} bytes; expect >30k)"
fi

if grep -q 'BLUPOINT_INJECT_MODE\|inject-mode' "${DIR}/run-disc-fix-luckfox.sh" 2>/dev/null; then
	ok 'run-disc-fix-luckfox.sh wires INJECT_MODE'
else
	bad 'run-disc-fix-luckfox.sh missing inject-mode'
fi

if grep -q '_kill_pgrep' /oem/usr/etc/init.d/S99ps5-disc-fix 2>/dev/null; then
	ok 'S99 stops python/run by PID (BusyBox killall misses python3 comm)'
else
	bad 'S99 missing _kill_pgrep — stale listeners survive stop'
fi

if grep -q "\\[p\\]ython.*fix-disc-drive.py" "${DIR}/run-disc-fix-luckfox.sh" 2>/dev/null; then
	ok 'single-listener guard (python-only, no ps self-match)'
else
	bad 'missing single-listener guard (rc=137 / false already-running risk)'
fi
if ! grep -q ensure-autostart "${DIR}/init/S98ps5-disc-fix-ipv6" 2>/dev/null; then
	ok 'S98 does not double-start S99 (no rc=137 on boot)'
else
	bad 'S98 still calls ensure-autostart — boot double-start kills listener'
fi

_imode="$(conf_val INJECT_MODE)"
case "${_imode}" in
	auto|"") ok 'luckfox.conf INJECT_MODE=auto' ;;
	test_connection|test|2) warn "INJECT_MODE=${_imode} — user asked to test auto only; set INJECT_MODE=auto" ;;
	*) bad "unknown INJECT_MODE=${_imode}" ;;
esac

_chain="$(conf_val CHAIN)"
if [ "${_chain}" = "2" ]; then
	ok 'luckfox.conf CHAIN=2 (DDD + pldmgr)'
elif [ "${_chain}" = "1" ]; then
	warn 'CHAIN=1 — no ps5-ddd-bypass (no disc pairing auto-dismiss)'
else
	bad "luckfox.conf CHAIN=${_chain:-?}"
fi

if [ -f "${LOCK}" ] && command -v python3 >/dev/null 2>&1; then
	set -- $(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); a=next(x for x in d['assets'] if x['id']=='ps5-ddd-bypass'); print(a.get('size',0), a.get('sha256',''), a.get('tag',''))" "${LOCK}" 2>/dev/null)
	DDD_EXPECT_BYTES="$(trim_n "${1:-$DDD_EXPECT_BYTES}")"
	DDD_EXPECT_SHA="$(trim_n "${2:-}")"
	_ddd_tag="${3:-}"
fi
_ddd="$(trim_n "$(wc -c < "${DIR}/ps5-ddd-bypass/ps5-ddd-bypass.elf" 2>/dev/null || echo 0)")"
if [ -n "${DDD_EXPECT_SHA}" ] && command -v sha256sum >/dev/null 2>&1; then
	_got_sha="$(sha256sum "${DIR}/ps5-ddd-bypass/ps5-ddd-bypass.elf" 2>/dev/null | awk '{print $1}')"
	if [ "${_got_sha}" = "${DDD_EXPECT_SHA}" ]; then
		ok "ps5-ddd-bypass.elf matches upstream.lock (${_ddd_tag:-pinned} sha256)"
	elif [ "$_ddd" -gt 120000 ]; then
		warn "ps5-ddd-bypass.elf sha mismatch — re-run sync-upstream or push"
	else
		bad "ps5-ddd-bypass.elf too small or wrong hash"
	fi
elif [ "$_ddd" -eq "$DDD_EXPECT_BYTES" ]; then
	ok "ps5-ddd-bypass.elf ${_ddd}B (Gl0ttis release size — auto-dismiss UI)"
elif [ "$_ddd" -gt 120000 ]; then
	warn "ps5-ddd-bypass.elf ${_ddd}B — re-run luckfox/sync-upstream.ps1"
else
	bad "ps5-ddd-bypass.elf ${_ddd}B — OLD build (~110872B); sync upstream DDD"
fi

if grep -q 'while True' "${DIR}/fix-disc-drive.py" 2>/dev/null; then
	ok 'fix-disc-drive.py has --always-on loop'
else
	bad 'fix-disc-drive.py missing always-on main loop'
fi

if grep -q ensure_ipv6 "${DIR}/fix-disc-drive.py" 2>/dev/null; then
	ok 'fix-disc-drive.py loads ipv6.ko if needed'
else
	bad 'fix-disc-drive.py missing ensure_ipv6'
fi

if [ -x "${DIR}/eth0-ps5-guard.sh" ]; then
	ok 'eth0-ps5-guard.sh present'
else
	bad 'missing eth0-ps5-guard.sh (static IP / udhcpc / ipv6)'
fi

if [ -f "${DIR}/payloads.manifest.ddd-pldmgr" ]; then
	while read -r line || [ -n "$line" ]; do
		line="$(echo "$line" | sed 's/#.*//; s/^[[:space:]]*//; s/[[:space:]]*$//')"
		[ -z "$line" ] && continue
		p="${DIR}/${line}"
		if [ -f "$p" ]; then ok "manifest.ddd-pldmgr -> $line"; else bad "manifest missing $p"; fi
	done < "${DIR}/payloads.manifest.ddd-pldmgr"
fi

for f in /oem/usr/etc/init.d/S98ps5-disc-fix-ipv6 /oem/usr/etc/init.d/S99ps5-disc-fix; do
	if [ -x "$f" ]; then ok "executable $f (RkLunch boot)"; else bad "missing or not executable $f — run sh /oem/ps5-disc-fix/ensure-autostart.sh"; fi
done

if command -v python3 >/dev/null 2>&1; then ok 'python3 in PATH'; else bad 'python3 missing'; fi
if command -v killall >/dev/null 2>&1; then ok 'killall in PATH'; else bad 'killall missing — cannot stop duplicate daemons'; fi
if [ "$(id -u)" -eq 0 ]; then ok 'running as root'; else bad 'must run as root'; fi

if python3 -m py_compile "${DIR}/fix-disc-drive.py" 2>/dev/null; then
	ok 'python3 compiles fix-disc-drive.py'
else
	bad 'fix-disc-drive.py syntax error'
fi

if [ ! -f /proc/net/if_inet6 ] && [ -f /oem/usr/ko/ipv6.ko ]; then
	insmod /oem/usr/ko/ipv6.ko 2>/dev/null || true
fi
if [ -f /proc/net/if_inet6 ]; then
	ok 'IPv6 enabled (/proc/net/if_inet6)'
else
	bad 'IPv6 not available — load /oem/usr/ko/ipv6.ko or wrong firmware image'
fi

IFACE=eth0
ip link set "${IFACE}" up 2>/dev/null || true
if ip -6 addr add fe80::1/64 dev "${IFACE}" 2>/dev/null; then
	ok 'can assign fe80::1 on eth0 (BusyBox ip)'
elif ip -6 addr show dev "${IFACE}" 2>/dev/null | grep -q 'fe80::1'; then
	ok 'fe80::1 already on eth0'
else
	if [ -f /proc/net/if_inet6 ]; then
		warn 'could not add fe80::1 on eth0 (try with Ethernet linked)'
	else
		bad 'cannot configure IPv6 on eth0'
	fi
fi

CARRIER="$(cat /sys/class/net/${IFACE}/carrier 2>/dev/null || echo 0)"
if [ "$CARRIER" = "1" ]; then
	ok "eth0 carrier=1 (link up)"
	if ping -c1 -W2 10.77.0.2 >/dev/null 2>&1; then
		ok 'ping 10.77.0.2'
	else
		warn 'link up but no ping — PS5 manual IP 10.77.0.2 / gateway 10.77.0.1 / console on'
	fi
else
	warn "eth0 carrier=${CARRIER} — need cable Luckfox RJ45 <-> PS5 LAN, PS5 powered on"
fi

DCOUNT="$(ps_count ps5-disc-fix-da)"
PCOUNT="$(ps w 2>/dev/null | grep fix-disc-drive.py | grep python | grep -v grep | wc -l | tr -d ' \t\r\n')"
PCOUNT="$(trim_n "${PCOUNT:-0}")"
if [ "$DCOUNT" -eq 1 ]; then
	ok 'single ps5-disc-fix-daemon'
elif [ "$DCOUNT" -gt 1 ]; then
	bad "multiple ps5-disc-fix-daemon ($DCOUNT) — sh /oem/usr/etc/init.d/S99ps5-disc-fix restart"
else
	:
fi
if [ "$PCOUNT" -eq 1 ]; then
	ok 'single python listener (fix-disc-drive.py)'
elif [ "$PCOUNT" -ge 2 ]; then
	bad "multiple python listeners ($PCOUNT) — OOM risk; restart S99"
else
	bad 'no python listener — restart S99; if log shows Killed check dmesg (OOM on Luckfox RAM)'
fi

_avail="$(awk '/MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null || echo 0)"
_avail="$(trim_n "${_avail:-0}")"
if [ "$_avail" -gt 0 ] && [ "$_avail" -lt 4096 ]; then
	warn "MemAvailable=${_avail}kB — listener may OOM-kill when exploit starts; prepare-low-mem.sh runs on start"
fi
if dmesg 2>/dev/null | tail -20 | grep -q 'Killed process.*python3'; then
	warn 'dmesg shows OOM kill of python3 — free RAM (stop rkipc) or reboot Luckfox before test'
fi

if [ -f "${DIR}/ps5-disc-fix.log" ]; then
	_k137="$(log_count 'listener exited rc=137' "${DIR}/ps5-disc-fix.log")"
	_oldddd="$(log_count 'ps5-ddd-bypass.elf (110872' "${DIR}/ps5-disc-fix.log")"
	if [ "$_k137" -gt 3 ]; then
		warn "log has ${_k137}x rc=137 (listeners killed each other) — fixed by single daemon; restart S99 after push"
	fi
	if [ "$_oldddd" -gt 0 ]; then
		warn "log shows old DDD bypass (~110872B) — previous tests had NO Gl0ttis auto-dismiss; re-run chain after push"
	fi
fi

echo "=== summary: fail=${FAIL} warn=${WARN} ==="
if [ "$FAIL" -gt 0 ]; then
	echo 'PREFLIGHT FAILED — fix before user hardware test.'
	exit 1
fi
if [ "$WARN" -gt 0 ]; then
	echo 'Software OK; see WARN (link/PS5 or stale log from old DDD).'
fi
exit 0
