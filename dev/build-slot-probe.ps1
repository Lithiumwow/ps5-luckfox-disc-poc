param([int]$Slot = 0)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_wsl-make.ps1"
Invoke-DddMake "DISMISS_PROBE=1 SLOT=$Slot VERSION=probe-slot-$Slot"
$Root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $Root 'ps5-ddd-bypass\ps5-dismiss-slot.elf'
$stamp = Join-Path $PSScriptRoot "probe-slot-$Slot.elf"
Copy-Item -LiteralPath $out -Destination $stamp -Force
Set-Content (Join-Path $PSScriptRoot 'current-dismiss-slot.txt') -Value $Slot
Write-Host "`n=== PROBE ELF: gate1+$Slot ===" -ForegroundColor Yellow
Write-Host "Send with: .\dev\send-probe-slot.ps1 -Slot $Slot" -ForegroundColor Cyan