# Push PS5 Disc-Fix to Luckfox (ADB, root shell). Installs under /oem/ps5-disc-fix (survives reboot).
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $PSCommandPath
$Root = Split-Path -Parent $Here
$InstallDir = '/oem/ps5-disc-fix'

function Write-UnixLf {
    param([string]$Path)
    $text = [System.IO.File]::ReadAllText($Path) -replace "`r`n", "`n" -replace "`r", "`n"
    if (-not $text.EndsWith("`n")) { $text += "`n" }
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $text, $utf8)
}

function Normalize-TreeLf {
    param([string]$Dir)
    Get-ChildItem -Path $Dir -Recurse -File -Include *.sh,*.conf,*.manifest,S98*,S99* | ForEach-Object {
        Write-UnixLf $_.FullName
    }
}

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
Copy-Item (Join-Path $Here 'payloads.manifest*'), (Join-Path $Here 'CHAINS.md'), (Join-Path $Here 'luckfox.conf'), (Join-Path $Here 'run-disc-fix-luckfox.sh'), (Join-Path $Here 'ps5-disc-fix-daemon.sh'), (Join-Path $Here 'eth0-ps5-guard.sh'), (Join-Path $Here 'status.sh'), (Join-Path $Here 'verify-on-device.sh'), (Join-Path $Here 'SETUP-LUCKFOX-PICO.md'), (Join-Path $Here 'set-network-adb.ps1'), (Join-Path $Here 'restart-disc-fix-adb.ps1') $stage

$s98src = Join-Path $env:TEMP 'S98ps5-disc-fix-ipv6'
$s99src = Join-Path $env:TEMP 'S99ps5-disc-fix'
Copy-Item (Join-Path $Here 'S98ps5-disc-fix-ipv6') $s98src
Copy-Item (Join-Path $Here 'S99ps5-disc-fix') $s99src
Normalize-TreeLf $stage
Write-UnixLf $s98src
Write-UnixLf $s99src

adb shell "mkdir -p $InstallDir"
adb push (Join-Path $stage '.') "${InstallDir}/"
adb push $s98src /etc/init.d/S98ps5-disc-fix-ipv6
adb push $s99src /etc/init.d/S99ps5-disc-fix

$chmodLine = "chmod +x /etc/init.d/S98ps5-disc-fix-ipv6 /etc/init.d/S99ps5-disc-fix; chmod +x $InstallDir/eth0-ps5-guard.sh $InstallDir/fix-disc-drive.sh $InstallDir/run-disc-fix-luckfox.sh $InstallDir/ps5-disc-fix-daemon.sh $InstallDir/status.sh $InstallDir/verify-on-device.sh; chmod 644 $InstallDir/luckfox.conf; insmod /oem/usr/ko/ipv6.ko 2>/dev/null || true; /etc/init.d/S98ps5-disc-fix-ipv6 start; /etc/init.d/S99ps5-disc-fix restart"
adb shell $chmodLine

function Get-RemoteSize([string]$path) {
    $raw = (adb shell "wc -c < $path" 2>$null | Out-String).Trim()
    if ($raw -match '(\d+)') { return [int]$Matches[1] }
    return 0
}
$py = Get-RemoteSize "$InstallDir/fix-disc-drive.py"
$run = Get-RemoteSize "$InstallDir/run-disc-fix-luckfox.sh"
$conf = Get-RemoteSize "$InstallDir/luckfox.conf"
if ([int]$py -lt 1000) { throw "fix-disc-drive.py size $py on device" }
if ([int]$run -lt 100) { throw "run-disc-fix-luckfox.sh truncated ($run bytes) — do not use sed -i on device" }
if ([int]$conf -lt 50) { throw "luckfox.conf truncated ($conf bytes)" }

Write-Host "Pushed to $InstallDir on $dev"
Write-Host 'Autostart: /etc/init.d/S99ps5-disc-fix (daemon waits for eth0, then exploit + payloads).'
Write-Host 'Each success: Relapse -> DDD bypass -> Payload Manager (payloads.manifest). Log: /oem/ps5-disc-fix.log'
Write-Host 'Running post-deploy preflight...'
& (Join-Path $Here 'verify-disc-fix.ps1')
if ($LASTEXITCODE -ne 0) { throw 'Post-deploy preflight failed — fix before user tests hardware.' }