param(
    [int]$S1 = 2,
    [int]$S2 = 3,
    [switch]$Wide,
    [switch]$WithPldmgr
)
$ErrorActionPreference = 'Stop'
$build = Join-Path $PSScriptRoot 'build-dismiss-dev.ps1'
$run = Join-Path $PSScriptRoot 'run-relapse-wifi.ps1'
if ($Wide) { & $build -S1 $S1 -S2 $S2 -Wide } else { & $build -S1 $S1 -S2 $S2 }
if ($WithPldmgr) { & $run -WithPldmgr } else { & $run }