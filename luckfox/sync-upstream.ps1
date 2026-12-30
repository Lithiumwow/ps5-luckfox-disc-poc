# Download upstream release ELFs per luckfox/upstream.lock.json; update lock checksums.
# Usage: .\luckfox\sync-upstream.ps1 [-Id ps5-ddd-bypass,pldmgr] [-Pin]
#   -Pin  use lock.tag instead of latest (no tag bump)
param(
    [string]$Id = '',
    [switch]$Pin
)

$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $PSCommandPath
$Root = Split-Path -Parent $Here
$LockPath = Join-Path $Here 'upstream.lock.json'

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'Install GitHub CLI (gh) and run: gh auth login'
}
if (-not (Test-Path $LockPath)) { throw "Missing $LockPath" }

$lock = Get-Content $LockPath -Raw | ConvertFrom-Json
$ids = @()
if ($Id) { $ids = $Id -split ',' | ForEach-Object { $_.Trim() } }

function Get-ReleaseTag([string]$repo, [string]$track, [string]$pinnedTag) {
    if ($Pin -or $track -ne 'latest') { return $pinnedTag }
    $t = gh api "repos/$repo/releases/latest" --jq .tag_name 2>$null
    if (-not $t) { throw "No latest release for $repo" }
    return $t.Trim()
}

function Get-Sha256([string]$path) {
    $h = Get-FileHash -Path $path -Algorithm SHA256
    return $h.Hash.ToLowerInvariant()
}

$changed = $false
foreach ($asset in $lock.assets) {
    if ($ids.Count -gt 0 -and ($ids -notcontains $asset.id)) { continue }

    $tag = Get-ReleaseTag $asset.repo $asset.track $asset.tag
    $dest = Join-Path $Root ($asset.dest -replace '/', '\')
    $destDir = Split-Path -Parent $dest
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null

    $tmp = Join-Path $env:TEMP "upstream-sync-$($asset.id)"
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null

    Write-Host "[$($asset.id)] $tag from $($asset.repo) ..."
    gh release download $tag -R $asset.repo -D $tmp --pattern $asset.downloadPattern
    $elf = Get-ChildItem $tmp -Filter *.elf -Recurse | Select-Object -First 1
    if (-not $elf) { throw "No .elf for $($asset.id) release $tag" }

    $oldHash = [string]$asset.sha256
    Copy-Item -Force $elf.FullName $dest
    $newHash = Get-Sha256 $dest
    $newSize = (Get-Item $dest).Length

    if ($oldHash -and $oldHash -ne $newHash) { $script:changed = $true }
    elseif (-not $oldHash) { $script:changed = $true }
    if ($asset.tag -ne $tag) { $script:changed = $true }

    $asset.tag = $tag
    $asset.sha256 = $newHash
    $asset.size = $newSize
    Write-Host "  -> $dest ($newSize bytes, sha256=$newHash)"
}

# Manifests: stable payloads/pldmgr.elf path
$pldmgrDest = 'payloads/pldmgr.elf'
foreach ($mf in @(
        (Join-Path $Here 'payloads.manifest'),
        (Join-Path $Here 'payloads.manifest.ddd-pldmgr'),
        (Join-Path $Here 'payloads.manifest.pldmgr-only')
    )) {
    if (-not (Test-Path $mf)) { continue }
    $text = Get-Content $mf -Raw
    $newText = $text -replace 'payloads/pldmgr_v[\d.]+\.elf', $pldmgrDest
    if ($newText -ne $text) {
        Set-Content -Path $mf -Value $newText -NoNewline -Encoding utf8
        $changed = $true
        Write-Host "Updated manifest: $mf"
    }
}

$json = $lock | ConvertTo-Json -Depth 6
# Keep file human-readable (PowerShell ConvertTo-Json is one-liner; acceptable for lock)
[System.IO.File]::WriteAllText($LockPath, ($json + "`n"), (New-Object System.Text.UTF8Encoding $false))

if ($changed) {
    Write-Host "`nUpstream assets updated. Commit luckfox/upstream.lock.json, binaries, and manifests; redeploy push-disc-fix-adb.ps1."
} else {
    Write-Host "`nNo changes (already at resolved releases)."
}