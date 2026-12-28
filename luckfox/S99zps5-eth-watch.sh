#!/bin/sh
# Runs after S99ps5-disc-fix in RkLunch rcS. Factory post_chk still spawns udhcpc on eth0;
# keep killing it and re-applying static PS5-LAN settings so the link stays stable.
GUARD=/oem/ps5-disc-fix/eth0-ps5-guard.sh
case "$1" in
start)
	(
		while true; do
			killall udhcpc 2>/dev/null
			[ -x "${GUARD}" ] && "${GUARD}" 2>/dev/null
			sleep 2
		done
	) &
	;;
esac
exit 0