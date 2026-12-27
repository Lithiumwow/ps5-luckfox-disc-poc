param(
    [int]$S1 = 2,
    [int]$S2 = 3,
    [switch]$Wide
)
$ErrorActionPreference = 'Stop'

function ConvertTo-WslPath([string]$WinPath) {
    $p = $WinPath -replace '\\', '/'
    if ($p -match '^([A-Za-z]):/(.*)') {
        return "/mnt/$($Matches[1].ToLower())/$($Matches[2])"
    }
    throw "Not a Windows path: $WinPath"
}

$Root = Split-Path $PSScriptRoot -Parent
$Ddd = Join-Path $Root 'ps5-ddd-bypass'
$Sdk = $env:PS5_PAYLOAD_SDK
if (-not $Sdk) {
    $Sdk = 'd:\Playstation5Backportproject\ps5-payload-sdk-install\ps5-payload-sdk'
}
if (-not (Test-Path (Join-Path $Sdk 'toolchain\prospero.mk')) -and -not (Test-Path (Join-Path $Sdk 'make\toolchain.mk'))) {
    throw "PS5_PAYLOAD_SDK not found at $Sdk"
}
$wslSdk = ConvertTo-WslPath (Resolve-Path -LiteralPath $Sdk).Path
$wslDdd = ConvertTo-WslPath (Resolve-Path -LiteralPath $Ddd).Path
$ver = "dev-dismiss-$S1-$S2"
$wideFlag = if ($Wide) { 'DISMISS_DEV_WIDE=1' } else { 'DISMISS_DEV_WIDE=0' }
$cmd = "cd '$wslDdd' && PS5_PAYLOAD_SDK='$wslSdk' DISMISS_DEV=1 S1=$S1 S2=$S2 $wideFlag VERSION=$ver make clean all"
Write-Host $cmd
wsl bash -lc $cmd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Built $Ddd\ps5-ddd-bypass.elf ($ver)"