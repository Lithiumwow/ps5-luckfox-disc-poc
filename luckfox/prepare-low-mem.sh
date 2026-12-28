#!/bin/sh
# Luckfox Pico has ~32MiB RAM; fix-disc-drive + exploit.py needs two python3 processes.
sync
if [ -w /proc/sys/vm/drop_caches ]; then
	echo 3 >/proc/sys/vm/drop_caches 2>/dev/null || true
fi
killall rkipc 2>/dev/null
killall udhcpc 2>/dev/null
# Optional headroom (~1–2 MiB) on Pico-class boards while python + exploit run.
killall ntpd 2>/dev/null
killall telnetd 2>/dev/null