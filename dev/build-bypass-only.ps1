# Full DDD gates only — no dismiss probe bytes (use once per Relapse session).
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_wsl-make.ps1"
Invoke-DddMake "BYPASS_ONLY=1 VERSION=dev-bypass-only"
Write-Host 'Built ps5-ddd-bypass.elf (bypass only, no dismiss tries)' -ForegroundColor Green