# Preflight before user hardware test: local tree + Luckfox over ADB.
# Exit 1 on any FAIL. Warnings are OK for disconnected Ethernet.
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $PSCommandPath
$Root = Split-Path -Parent $Here

$fail = 0
function Pass($m) { Write-Host "[PASS] $m" -ForegroundColor Green }
function Fail($m) { Write-Host "[FAIL] $m" -ForegroundColor Red; $script:fail++ }
function Warn($m) { Write-Host "[WARN] $m" -ForegroundColor Yellow }

Write-Host "`n=== PS5 disc-fix LOCAL preflight ===`n"

$localFiles = @(
    (Join-Path $Root 'fix-disc-drive.py'),
    (Join-Path $Root 'blu-point/exploit.py'),
    (Join-Path $Root 'ps5-ddd-bypass/ps5-ddd-bypass.elf'),
    (Join-Path $Here 'payloads/pldmgr_v0.6.6.elf'),
    (Join-Path $Here 'payloads.manifest'),
    (Join-Path $Here 'run-disc-fix-luckfox.sh'),
    (Join-Path $Here 'ps5-disc-fix-daemon.sh'),
    (Join-Path $Here 'S98ps5-disc-fix-ipv6'),
    (Join-Path $Here 'S99ps5-disc-fix')
)
foreach ($f in $localFiles) {
    if (Test-Path $f) { Pass "present $f" } else { Fail "missing $f" }
}

$py = Join-Path $Root 'fix-disc-drive.py'
if ((Get-Item $py).Length -gt 10000) { Pass "fix-disc-drive.py $((Get-Item $py).Length) bytes" } else { Fail "fix-disc-drive.py too small" }
python -m py_compile $py 2>$null
if ($LASTEXITCODE -eq 0) { Pass 'fix-disc-drive.py compiles' } else { Fail 'fix-disc-drive.py compile error' }

$manifest = Join-Path $Here 'payloads.manifest'
Get-Content $manifest | ForEach-Object {
    $line = ($_ -replace '#.*', '').Trim()
    if (-not $line) { return }
    $p = Join-Path $Here ($line -replace '/', '\')
    if ($line -match 'luckfox') { $p = Join-Path $Root ($line -replace '/', '\') }
    if ($line -match '^ps5-ddd') { $p = Join-Path $Root ($line -replace '/', '\') }
    if (Test-Path $p) { Pass "manifest $line" } else { Fail "manifest missing $p" }
}

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Warn 'adb not on PATH — skipping on-device checks'
    if ($fail -gt 0) { exit 1 }
    exit 0
}

$dev = adb devices 2>&1 | Select-String 'device$' | Select-Object -First 1
if (-not $dev) {
    Warn 'No ADB device — skipping on-device checks (plug USB for full verify)'
    if ($fail -gt 0) { exit 1 }
    exit 0
}

Write-Host "`n=== PS5 disc-fix ON-DEVICE preflight (ADB) ===`n"
adb push (Join-Path $Here 'verify-on-device.sh') /opt/ps5-disc-fix/verify-on-device.sh | Out-Null
$onDevice = adb shell "sed -i 's/\r$//' /opt/ps5-disc-fix/verify-on-device.sh; chmod +x /opt/ps5-disc-fix/verify-on-device.sh; sh /opt/ps5-disc-fix/verify-on-device.sh" 2>&1 | Out-String
Write-Host $onDevice
if ($onDevice -match '\[FAIL\]') { $fail++ }

if ($fail -gt 0) {
    Write-Host "`nPREFLIGHT FAILED ($fail) — fix before user hardware test.`n" -ForegroundColor Red
    exit 1
}
Write-Host "`nPREFLIGHT OK (see WARN lines for link/PS5 — test only after carrier=1).`n" -ForegroundColor Green
exit 0