# Push PS5 Disc-Fix to Luckfox (ADB, root shell). Excludes firmware/SocToolKit.
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $PSCommandPath
$Root = Split-Path -Parent $Here

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    throw 'adb not on PATH'
}
$dev = (adb devices | Select-String 'device$' | Select-Object -First 1)
if (-not $dev) { throw 'No ADB device — plug Luckfox USB (normal boot).' }

$stage = Join-Path $env:TEMP 'ps5-disc-fix-push'
Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $stage, (Join-Path $stage 'blu-point'), (Join-Path $stage 'ps5-ddd-bypass'), (Join-Path $stage 'payloads') | Out-Null

$pldmgr = Join-Path $Here 'payloads\pldmgr_v0.6.6.elf'
if (-not (Test-Path $pldmgr)) {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        throw "Missing $pldmgr — install GitHub CLI (gh) or download pldmgr_v0.6.6.elf from itsPLK/ps5-payload-manager releases."
    }
    Write-Host "Downloading PS5 Payload Manager (pldmgr_v0.6.6.elf)..."
    gh release download v0.6.6 -R itsPLK/ps5-payload-manager -D (Join-Path $Here 'payloads') --pattern 'pldmgr_v0.6.6.elf'
}

Copy-Item (Join-Path $Root 'fix-disc-drive.py'), (Join-Path $Root 'fix-disc-drive.sh') $stage
Copy-Item (Join-Path $Root 'blu-point\*') (Join-Path $stage 'blu-point') -Recurse -Exclude '__pycache__'
Copy-Item (Join-Path $Root 'ps5-ddd-bypass\ps5-ddd-bypass.elf') (Join-Path $stage 'ps5-ddd-bypass')
Copy-Item $pldmgr (Join-Path $stage 'payloads')
Copy-Item (Join-Path $Here 'payloads.manifest'), (Join-Path $Here 'luckfox.conf'), (Join-Path $Here 'run-disc-fix-luckfox.sh'), (Join-Path $Here 'ps5-disc-fix-daemon.sh'), (Join-Path $Here 'eth0-ps5-guard.sh'), (Join-Path $Here 'status.sh'), (Join-Path $Here 'verify-on-device.sh'), (Join-Path $Here 'S99ps5-disc-fix') $stage

adb shell 'mkdir -p /opt/ps5-disc-fix'
adb push (Join-Path $stage '.') /opt/ps5-disc-fix/
adb push (Join-Path $Here 'S98ps5-disc-fix-ipv6') /etc/init.d/S98ps5-disc-fix-ipv6
adb push (Join-Path $Here 'S99ps5-disc-fix') /etc/init.d/S99ps5-disc-fix
adb shell "sed -i 's/\r$//' /etc/init.d/S98ps5-disc-fix-ipv6 /etc/init.d/S99ps5-disc-fix /opt/ps5-disc-fix/*.sh /opt/ps5-disc-fix/luckfox.conf 2>/dev/null; chmod +x /etc/init.d/S98ps5-disc-fix-ipv6 /opt/ps5-disc-fix/eth0-ps5-guard.sh /opt/ps5-disc-fix/fix-disc-drive.sh /opt/ps5-disc-fix/run-disc-fix-luckfox.sh /opt/ps5-disc-fix/ps5-disc-fix-daemon.sh /etc/init.d/S99ps5-disc-fix; /etc/init.d/S98ps5-disc-fix-ipv6 start; /etc/init.d/S99ps5-disc-fix restart"

$bytesRaw = (adb shell 'wc -c /opt/ps5-disc-fix/fix-disc-drive.py' 2>$null | Out-String).Trim()
$bytes = if ($bytesRaw -match '(\d+)') { [int]$Matches[1] } else { 0 }
if ($bytes -lt 1000) {
    throw "Deploy verify failed: /opt/ps5-disc-fix/fix-disc-drive.py is $bytes bytes (expected ~20k). Re-push."
}

Write-Host 'Pushed to /opt/ps5-disc-fix on' $dev
Write-Host 'Autostart: /etc/init.d/S99ps5-disc-fix (daemon waits for eth0, then exploit + payloads).'
Write-Host 'Each success: Relapse -> DDD bypass -> Payload Manager (payloads.manifest). Log: /oem/ps5-disc-fix.log'
Write-Host 'Running post-deploy preflight...'
& (Join-Path $Here 'verify-disc-fix.ps1')
if ($LASTEXITCODE -ne 0) { throw 'Post-deploy preflight failed — fix before user tests hardware.' }