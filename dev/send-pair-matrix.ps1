# One pair at a time with pause — watch TV between each.
param([int]$PauseSec = 12)
$pairs = @(
    @(2, 3), @(8, 9), @(10, 11), @(4, 5), @(2, 8), @(3, 9)
)
$send = Join-Path $PSScriptRoot 'send-pair-probe.ps1'
foreach ($p in $pairs) {
    Write-Host "`n===== gate1+$($p[0]) and +$($p[1]) (0x01) =====" -ForegroundColor Cyan
    & $send -A $p[0] -B $p[1]
    Start-Sleep -Seconds $PauseSec
}
foreach ($p in @(@(2, 3), @(8, 9))) {
    Write-Host "`n===== gate1+$($p[0]) and +$($p[1]) (0x00) =====" -ForegroundColor Magenta
    & $send -A $p[0] -B $p[1] -Zero
    Start-Sleep -Seconds $PauseSec
}
Write-Host "Pair matrix done. Reply cleared at pair X or none." -ForegroundColor Yellow