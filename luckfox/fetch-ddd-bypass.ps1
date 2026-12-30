# Download official Gl0ttis ps5-ddd-bypass release ELF into ps5-ddd-bypass/ps5-ddd-bypass.elf
param(
    [string]$Tag = ''  # empty = latest GitHub release
)

$ErrorActionPreference = 'Stop'
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'Install GitHub CLI (gh) and auth: gh auth login'
}

$Root = Split-Path $PSScriptRoot -Parent
$OutDir = Join-Path $Root 'ps5-ddd-bypass'
$elf = Join-Path $OutDir 'ps5-ddd-bypass.elf'
$tmp = Join-Path $env:TEMP 'ps5-ddd-bypass-dl'

Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
if (-not $Tag) {
    $Tag = (gh api repos/Gl0ttis/ps5-ddd-bypass/releases/latest --jq .tag_name).Trim()
    Write-Host "Using latest release: $Tag"
}
gh release download $Tag -R Gl0ttis/ps5-ddd-bypass -D $tmp --pattern '*.elf'
$downloaded = Get-ChildItem $tmp -Filter '*.elf' | Select-Object -First 1
if (-not $downloaded) { throw "No .elf in release $Tag" }
Copy-Item -Force $downloaded.FullName $elf
Write-Host "Installed $($downloaded.Name) -> $elf"
Write-Host 'Redeploy: .\luckfox\push-disc-fix-adb.ps1'