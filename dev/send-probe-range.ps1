param(
    [int]$From = 1,
    [int]$To = 12,
    [int]$PauseSec = 3
)
$send = Join-Path $PSScriptRoot 'send-probe-slot.ps1'
for ($s = $From; $s -le $To; $s++) {
    Write-Host "`n======== gate1+$s ========" -ForegroundColor Cyan
    & $send -Slot $s
    if ($s -lt $To) { Start-Sleep -Seconds $PauseSec }
}
Write-Host "`nDone slots $From..$To. Tell me which slot (if any) cleared BOTH OK screens." -ForegroundColor Yellow