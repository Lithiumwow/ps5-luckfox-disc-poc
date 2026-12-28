#!/bin/sh
# Copy init scripts to RkLunch path only (no start — caller runs S99 once).
OEM_INIT=/oem/usr/etc/init.d
SRC=/oem/ps5-disc-fix/init
MIN=100

mkdir -p "${OEM_INIT}"
for f in S98ps5-disc-fix-ipv6 S99ps5-disc-fix S99zps5-eth-watch; do
	[ -f "${SRC}/${f}" ] || continue
	sz="$(wc -c < "${SRC}/${f}" 2>/dev/null || echo 0)"
	[ "${sz}" -ge "${MIN}" ] || continue
	cp -f "${SRC}/${f}" "${OEM_INIT}/${f}"
	chmod 755 "${OEM_INIT}/${f}"
done
if [ -x "${OEM_INIT}/S99zps5-eth-watch" ]; then
	sh "${OEM_INIT}/S99zps5-eth-watch" start 2>/dev/null || true
fi
exit 0