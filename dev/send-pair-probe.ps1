param(
    [int]$A = 2,
    [int]$B = 3,
    [switch]$Zero,
    [string]$Ps5Ip = '10.77.0.2'
)
$ErrorActionPreference = 'Stop'
$Dev = $PSScriptRoot
$name = if ($Zero) { "probe-pair-${A}-${B}-zero.elf" } else { "probe-pair-${A}-${B}.elf" }
$probe = Join-Path $Dev $name
if (-not (Test-Path $probe)) {
    if ($Zero) { & (Join-Path $Dev 'build-pair-probe.ps1') -A $A -B $B -Zero }
    else { & (Join-Path $Dev 'build-pair-probe.ps1') -A $A -B $B }
}
$data = [IO.File]::ReadAllBytes($probe)
$tcp = New-Object System.Net.Sockets.TcpClient
$tcp.Connect($Ps5Ip, 9021)
$stream = $tcp.GetStream()
$stream.Write($data, 0, $data.Length)
$stream.Flush()
Start-Sleep -Milliseconds 800
$buf = New-Object byte[] 16384
$read = 0
try {
    while ($stream.DataAvailable) {
        $n = $stream.Read($buf, $read, $buf.Length - $read)
        if ($n -le 0) { break }
        $read += $n
    }
} catch {}
$tcp.Close()
Write-Host "Sent $name -> ${Ps5Ip}:9021" -ForegroundColor Green
if ($read -gt 0) { Write-Host ([Text.Encoding]::UTF8.GetString($buf, 0, $read)) }