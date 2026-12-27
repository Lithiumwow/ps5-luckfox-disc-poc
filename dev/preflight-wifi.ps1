# Run as Administrator before Start-WiFi-Relapse.bat — must pass.
$ErrorActionPreference = 'Stop'
$DevDir = $PSScriptRoot
$Root = Split-Path $DevDir -Parent
$Conf = Join-Path $DevDir 'wifi-dev.local.conf'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'FAIL: not Administrator' -ForegroundColor Red
    exit 1
}

function Ok($m) { Write-Host "OK  $m" -ForegroundColor Green }
function Bad($m) { Write-Host "FAIL  $m" -ForegroundColor Red; $script:fail = $true }

$fail = $false
$py = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python314\python.exe'
if (-not (Test-Path $py)) { $py = 'python' }

Ok 'Administrator'
if (-not (Test-Path $Conf)) { Bad "missing $Conf (copy wifi-dev.conf.example)" } else { Ok "config $Conf" }
if (-not (Test-Path (Join-Path $Root 'fix-disc-drive.py'))) { Bad 'fix-disc-drive.py' } else { Ok 'fix-disc-drive.py' }
if (-not (Test-Path (Join-Path $Root 'ps5-ddd-bypass\ps5-ddd-bypass.elf'))) { Bad 'ps5-ddd-bypass.elf (run build-dismiss-dev.ps1)' } else { Ok 'ps5-ddd-bypass.elf' }

& $py -c "import scapy" 2>$null
if ($LASTEXITCODE -ne 0) { Bad 'python -c "import scapy" — pip install scapy + Npcap' } else { Ok 'scapy import' }

$iface = 'WiFi'
if (Test-Path $Conf) {
    $line = Get-Content $Conf | Where-Object { $_ -match '^\s*IFACE=' } | Select-Object -First 1
    if ($line) { $iface = ($line -split '=', 2)[1].Trim() }
}
$ad = Get-NetAdapter -Name $iface -ErrorAction SilentlyContinue
if (-not $ad) { Bad "adapter '$iface' not found (Get-NetAdapter)" } else { Ok "adapter $iface (index $($ad.InterfaceIndex))" }

$smoke = Join-Path $DevDir 'preflight-smoke.log'
$smokeErr = "$smoke.err"
$args = @('-X', 'utf8', '-B', '-u', (Join-Path $Root 'blu-point\exploit.py'), '--iface', $iface,
    '--target-ip', '10.77.0.2', '--firmware', '9.60', '--payload', 'relapse', '--s2-wait', '1',
    '--skip-stage1-reply', '--fire-on-request', '--ra-dest', 'fe80::1')
$p = Start-Process -FilePath $py -ArgumentList $args -WorkingDirectory $Root -PassThru -NoNewWindow `
    -RedirectStandardOutput $smoke -RedirectStandardError $smokeErr
$null = $p.WaitForExit(8000)
if (-not $p.HasExited) { $p.Kill(); Ok 'exploit smoke start (still listening — expected)' }
elseif ($p.ExitCode -eq 0) { Ok 'exploit smoke exited 0' }
else {
    $tail = @(Get-Content $smoke, $smokeErr -ErrorAction SilentlyContinue | Select-Object -Last 8)
    Bad "exploit smoke exit $($p.ExitCode): $($tail -join ' | ')"
}
Remove-Item $smoke, $smokeErr -ErrorAction SilentlyContinue

if ($fail) { exit 1 }
Write-Host "`nPreflight passed. Run Start-WiFi-Relapse.bat" -ForegroundColor Cyan
exit 0