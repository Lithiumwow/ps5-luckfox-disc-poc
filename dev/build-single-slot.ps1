param([int]$Slot = 0)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_wsl-make.ps1"
Invoke-DddMake "DISMISS_DEV_SINGLE=1 SLOT=$Slot VERSION=dev-slot-$Slot"
Set-Content (Join-Path $PSScriptRoot 'current-dismiss-slot.txt') -Value $Slot
Write-Host "`n=== TEST gate1+$Slot (full DDD + single byte) ===" -ForegroundColor Yellow