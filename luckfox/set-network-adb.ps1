# Update /opt/ps5-disc-fix/luckfox.conf IPs on device and restart services.
param(
    [string]$HostIp = '10.77.0.1',
    [string]$Ps5Ip = '10.77.0.2',
    [string]$Firmware = 'auto',
    [string]$Iface = 'eth0'
)

$ErrorActionPreference = 'Stop'
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    throw 'adb not on PATH'
}
$dev = (adb devices | Select-String 'device$' | Select-Object -First 1)
if (-not $dev) { throw 'No ADB device — plug Luckfox USB (normal boot).' }

$repoConf = Join-Path $PSScriptRoot 'luckfox.conf'
$tmp = Join-Path $env:TEMP 'luckfox.conf'
$content = Get-Content $repoConf -Raw -ErrorAction Stop
$content = $content -replace '(?m)^HOST_IP=.*', "HOST_IP=$HostIp"
$content = $content -replace '(?m)^PS5_IP=.*', "PS5_IP=$Ps5Ip"
$content = $content -replace '(?m)^FW=.*', "FW=$Firmware"
$content = $content -replace '(?m)^IFACE=.*', "IFACE=$Iface"
[System.IO.File]::WriteAllText($tmp, $content.TrimEnd() + "`n", [System.Text.UTF8Encoding]::new($false))
adb push $tmp /oem/ps5-disc-fix/luckfox.conf | Out-Null
adb shell "chmod 644 /oem/ps5-disc-fix/luckfox.conf"
$bytes = (adb shell 'wc -c < /oem/ps5-disc-fix/luckfox.conf' 2>$null).Trim()
if ([int]$bytes -lt 50) { throw "luckfox.conf on device is only $bytes bytes — push failed." }

Write-Host "Updated luckfox.conf: HOST_IP=$HostIp PS5_IP=$Ps5Ip FW=$Firmware"
Write-Host 'Set matching manual IP on PS5 (gateway = HOST_IP), then restarting services...'

& (Join-Path $PSScriptRoot 'restart-disc-fix-adb.ps1')