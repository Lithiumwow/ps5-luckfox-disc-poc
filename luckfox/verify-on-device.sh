#!/bin/sh
# Run on Luckfox (root). Exit 0 only if all REQUIRED checks pass.
# Usage: adb shell 'sh /opt/ps5-disc-fix/verify-on-device.sh'
set -e
DIR=/opt/ps5-disc-fix
FAIL=0
WARN=0

ok() { echo "[PASS] $1"; }
bad() { echo "[FAIL] $1"; FAIL=$((FAIL + 1)); }
warn() { echo "[WARN] $1"; WARN=$((WARN + 1)); }

echo "=== PS5 disc-fix on-device preflight ==="

# --- deployed tree ---
for f in \
	"${DIR}/fix-disc-drive.py" \
	"${DIR}/blu-point/exploit.py" \
	"${DIR}/ps5-ddd-bypass/ps5-ddd-bypass.elf" \
	"${DIR}/payloads/pldmgr_v0.6.6.elf" \
	"${DIR}/payloads.manifest" \
	"${DIR}/run-disc-fix-luckfox.sh" \
	"${DIR}/ps5-disc-fix-daemon.sh" \
	"${DIR}/luckfox.conf"
do
	if [ -f "$f" ]; then ok "present $f"; else bad "missing $f"; fi
done

bytes="$(wc -c < "${DIR}/fix-disc-drive.py" 2>/dev/null || echo 0)"
if [ "$bytes" -gt 10000 ]; then
	ok "fix-disc-drive.py size=${bytes}"
else
	bad "fix-disc-drive.py truncated (${bytes} bytes)"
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

# --- manifest paths (Linux) ---
if [ -f "${DIR}/payloads.manifest" ]; then
	while read -r line || [ -n "$line" ]; do
		line="$(echo "$line" | sed 's/#.*//; s/^[[:space:]]*//; s/[[:space:]]*$//')"
		[ -z "$line" ] && continue
		p="${DIR}/${line}"
		if [ -f "$p" ]; then ok "manifest -> $line"; else bad "manifest missing $p"; fi
	done < "${DIR}/payloads.manifest"
fi

# --- init / autostart ---
for f in /etc/init.d/S98ps5-disc-fix-ipv6 /etc/init.d/S99ps5-disc-fix; do
	if [ -x "$f" ]; then ok "executable $f"; else bad "missing or not executable $f"; fi
done

# --- runtime deps ---
if command -v python3 >/dev/null 2>&1; then ok 'python3 in PATH'; else bad 'python3 missing'; fi
if [ "$(id -u)" -eq 0 ]; then ok 'running as root'; else bad 'must run as root'; fi

if python3 -m py_compile "${DIR}/fix-disc-drive.py" 2>/dev/null; then
	ok 'python3 compiles fix-disc-drive.py'
else
	bad 'fix-disc-drive.py syntax error'
fi

# --- IPv6 (REQUIRED for Blu-Point) ---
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
	# carrier=0 can still allow add on this kernel after ipv6 load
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

if ps w 2>/dev/null | grep -q 'ps5-disc-fix-daemon'; then
	ok 'ps5-disc-fix daemon process running'
else
	warn 'daemon not running — /etc/init.d/S99ps5-disc-fix start'
fi

echo "=== summary: fail=${FAIL} warn=${WARN} ==="
if [ "$FAIL" -gt 0 ]; then
	echo 'PREFLIGHT FAILED — do not ask user to test until fixed and re-run verify.'
	exit 1
fi
if [ "$WARN" -gt 0 ]; then
	echo 'Software OK; hardware/link warnings remain (expected until PS5 wired).'
fi
exit 0