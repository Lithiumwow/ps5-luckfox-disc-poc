param(
    [int]$Slot = -1,
    [string]$Ps5Ip = '10.77.0.2'
)
$ErrorActionPreference = 'Stop'
$Dev = $PSScriptRoot
if ($Slot -lt 0) {
    $Slot = [int](Get-Content (Join-Path $Dev 'current-dismiss-slot.txt') -Raw)
}
$probe = Join-Path $Dev "probe-slot-$Slot.elf"
if (-not (Test-Path $probe)) {
    & (Join-Path $Dev 'build-slot-probe.ps1') -Slot $Slot
}
$data = [IO.File]::ReadAllBytes($probe)
$tcp = New-Object System.Net.Sockets.TcpClient
$tcp.Connect($Ps5Ip, 9021)
$stream = $tcp.GetStream()
$stream.Write($data, 0, $data.Length)
$stream.Flush()
Start-Sleep -Milliseconds 500
$buf = New-Object byte[] 8192
$read = 0
try {
    if ($stream.DataAvailable) { $read = $stream.Read($buf, 0, $buf.Length) }
} catch {}
$tcp.Close()
Write-Host "Sent probe-slot-$Slot.elf ($($data.Length) bytes) -> ${Ps5Ip}:9021" -ForegroundColor Green
if ($read -gt 0) {
    Write-Host ([Text.Encoding]::UTF8.GetString($buf, 0, $read))
}
Write-Host "Did BOTH pairing OK modals close? (cleared / no)" -ForegroundColor Yellow