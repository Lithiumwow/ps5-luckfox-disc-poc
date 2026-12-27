param(
    [string]$Ps5Ip,
    [string]$Mac,
    [string]$Firmware = '9.60',
    [string]$Iface = '',
    [string]$Log = '',
    [switch]$WithPldmgr
)
# Native python.exe writes warnings/tracebacks to stderr; with Stop that aborts the listener early.
$ErrorActionPreference = 'Continue'

function Resolve-PythonExe {
    if ($env:PS5_DISC_FIX_PYTHON -and (Test-Path $env:PS5_DISC_FIX_PYTHON)) {
        return $env:PS5_DISC_FIX_PYTHON
    }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python314\python.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python313\python.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312\python.exe')
    )
    foreach ($p in $candidates) {
        if (Test-Path $p) { return $p }
    }
    return 'python'
}

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run in Administrator PowerShell (fix-disc-drive needs firewall access for DHCPv6).'
}

$Root = Split-Path $PSScriptRoot -Parent
$Cfg = @{}
$LocalConf = Join-Path $PSScriptRoot 'wifi-dev.local.conf'
if (Test-Path $LocalConf) {
    Get-Content -LiteralPath $LocalConf -Encoding UTF8 | ForEach-Object {
        $line = $_.Trim()
        if (-not $line -or $line.StartsWith('#')) { return }
        $eq = $line.IndexOf('=')
        if ($eq -lt 1) { return }
        $Cfg[$line.Substring(0, $eq).Trim()] = $line.Substring($eq + 1).Trim()
    }
}
function Get-Cfg([string]$Key, [string]$Default = '') {
    if ($Cfg.ContainsKey($Key) -and $Cfg[$Key]) { return $Cfg[$Key] }
    return $Default
}
$ps5IpVal = if ($Ps5Ip) { $Ps5Ip } else { (Get-Cfg 'PS5_IP') }
if (-not $ps5IpVal) { $ps5IpVal = Get-Cfg 'PS5IP' }
if (-not $ps5IpVal) { throw 'Set PS5_IP in dev/wifi-dev.local.conf or pass -Ps5Ip' }

$macVal = if ($Mac) { $Mac } else { (Get-Cfg 'PS5_MAC') }
if (-not $macVal) { $macVal = Get-Cfg 'PS5MAC' }

$Fw = Get-Cfg 'FW' 'auto'
if ($Firmware -ne '9.60') { $Fw = $Firmware }
$env:BLUPOINT_FW_FALLBACK = Get-Cfg 'FW_FALLBACK' '9.60'
$MacArg = @()
if ($macVal) { $MacArg = @('--mac', $macVal) }
$IfArg = @()
$ifaceUse = if ($Iface) { $Iface } else { (Get-Cfg 'IFACE') }
if ($ifaceUse) { $IfArg = @('--iface', $ifaceUse) }

$manifest = if ($WithPldmgr) {
    Join-Path $Root 'luckfox\payloads.manifest'
} else {
    Join-Path $PSScriptRoot 'manifest-ddd-only.manifest'
}

$dddRepeat = if (Get-Cfg 'DDD_REPEAT') { [int](Get-Cfg 'DDD_REPEAT') } else { 1 }
$s2Wait = if (Get-Cfg 'S2_WAIT') { [int](Get-Cfg 'S2_WAIT') } else { 300 }
$ifIndex = Get-Cfg 'IFINDEX'
$alwaysOn = (Get-Cfg 'ALWAYS_ON' '1') -match '^[1Yy]'
$env:BLUPOINT_SOLICIT_ATTEMPTS = if (Get-Cfg 'SOLICIT_ATTEMPTS') { Get-Cfg 'SOLICIT_ATTEMPTS' } else { '180' }
$env:BLUPOINT_SOLICIT_TIMEOUT = if (Get-Cfg 'SOLICIT_TIMEOUT') { Get-Cfg 'SOLICIT_TIMEOUT' } else { '30' }
$delay = 0

Set-Location $Root
Write-Host "Wi-Fi dev: PS5=$ps5IpVal FW=$Fw manifest=$manifest" -ForegroundColor Cyan
Write-Host "Listener: UNPLUG PS5 Ethernet (Luckfox). Full power-OFF then ON, OR Settings > Network > turn WI-FI off then on." -ForegroundColor Yellow
if ($alwaysOn) { Write-Host "Always-on: window keeps listening until you close it (up to hours)." -ForegroundColor DarkCyan }

$Python = Resolve-PythonExe
Write-Host "Using Python: $Python" -ForegroundColor DarkGray
if ($Python -eq 'python') {
    & $Python --version 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Python not found. Install Python or set PS5_DISC_FIX_PYTHON.' }
}
$env:PYTHONIOENCODING = 'utf-8'
$env:PYTHONUNBUFFERED = '1'
$pyArgs = @(
    '-X', 'utf8', '-B', '-u', (Join-Path $Root 'fix-disc-drive.py'),
    '--ps5-ip', $ps5IpVal,
    '--firmware', $Fw,
    '--s2-wait', "$s2Wait",
    '--manifest', $manifest,
    '--ddd-repeat', "$dddRepeat",
    '--delay-manifest', '0',
    '--no-prompt'
)
if ($alwaysOn) {
    $pyArgs += @('--always-on', '--always-on-retry', '15', '--always-on-cooldown', '10')
}
if ($ifaceUse) { $pyArgs += @('--iface', $ifaceUse) }
if ($ifIndex) { $pyArgs += @('--ifindex', "$ifIndex") }
if ($macVal) { $pyArgs += @('--mac', $macVal) }

if ($Log) {
    Write-Host "Live log: $Log" -ForegroundColor DarkGray
    '' | Set-Content -LiteralPath $Log -Encoding UTF8
}
& $Python @pyArgs 2>&1 | ForEach-Object {
    Write-Host $_
    if ($Log) { Add-Content -LiteralPath $Log -Value $_ -Encoding UTF8 }
}
exit $global:LASTEXITCODE