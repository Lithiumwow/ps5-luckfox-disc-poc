# Elevated wrapper — window stays open; logs to dev/relapse-wifi-*.log
$ErrorActionPreference = 'Continue'
$DevDir = $PSScriptRoot
$Root = Split-Path $DevDir -Parent
$Log = Join-Path $DevDir ("relapse-wifi-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Not elevated — click Yes on the UAC prompt when the outer launcher asks.' -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}

Write-Host "Logging to $Log" -ForegroundColor Cyan
try {
    & (Join-Path $DevDir 'run-relapse-wifi.ps1') -Ps5Ip '10.77.0.2' -Mac 'd4:f7:d5:93:2e:23' -Iface 'WiFi' -Log $Log
    $code = $LASTEXITCODE
} catch {
    $_ | Out-String | Tee-Object -FilePath $Log -Append
    $code = 1
}

Write-Host "`nExit code: $code. Log: $Log" -ForegroundColor $(if ($code -eq 0) { 'Green' } else { 'Yellow' })
Read-Host 'Press Enter to close this window'
exit $code