# Restart PS5 disc-fix networking + daemon on Luckfox (after config/IP changes).
$ErrorActionPreference = 'Stop'
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    throw 'adb not on PATH'
}
$dev = (adb devices | Select-String 'device$' | Select-Object -First 1)
if (-not $dev) { throw 'No ADB device — plug Luckfox USB (normal boot).' }

adb shell '/oem/ps5-disc-fix/eth0-ps5-guard.sh; /etc/init.d/S98ps5-disc-fix-ipv6 start; /etc/init.d/S99ps5-disc-fix restart; ip -4 addr show dev eth0; echo ---; cat /sys/class/net/eth0/carrier 2>/dev/null || echo no_eth0'

Write-Host "Restarted on $dev. Log: adb shell tail -f /oem/ps5-disc-fix.log"