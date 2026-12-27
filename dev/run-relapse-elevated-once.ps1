# Double-click or run from Cursor — requests admin, keeps window open via run-relapse-wifi-admin.ps1
$ErrorActionPreference = 'Stop'
$AdminScript = Join-Path $PSScriptRoot 'run-relapse-wifi-admin.ps1'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    & $AdminScript
    exit $LASTEXITCODE
}

Start-Process powershell.exe -Verb RunAs -ArgumentList @(
    '-NoProfile',
    '-ExecutionPolicy', 'Bypass',
    '-NoExit',
    '-File', $AdminScript
)
Write-Host 'UAC: click Yes — a second window will stay open for Relapse.' -ForegroundColor Cyan