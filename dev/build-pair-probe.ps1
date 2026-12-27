param(
    [int]$A = 2,
    [int]$B = 3,
    [switch]$Zero
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_wsl-make.ps1"
$z = if ($Zero) { 'PROBE_ZERO=1' } else { '' }
$ver = "probe-pair-$A-$B"
if ($Zero) { $ver += '-z' }
Invoke-DddMake "DISMISS_PROBE_PAIR=1 PA=$A PB=$B $z VERSION=$ver"
$stamp = Join-Path $PSScriptRoot "probe-pair-${A}-${B}.elf"
if ($Zero) { $stamp = Join-Path $PSScriptRoot "probe-pair-${A}-${B}-zero.elf" }
Copy-Item (Join-Path (Split-Path $PSScriptRoot -Parent) 'ps5-ddd-bypass\ps5-dismiss-slot.elf') $stamp -Force
Write-Host "Built $stamp" -ForegroundColor Green