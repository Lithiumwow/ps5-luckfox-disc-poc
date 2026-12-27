# Admin: 90s sniff — do we see ANY DHCPv6 from the PS5? Trigger PS5 while this runs.
$ErrorActionPreference = 'Continue'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run as Administrator'
}
$py = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python314\python.exe'
$Root = Split-Path $PSScriptRoot -Parent
$code = @'
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "blu-point"))
from poc import create_socket, resolve_interface, wait_msg, DHCP6_SOLICIT
resolve_interface("WiFi", 18)
sock, _ = create_socket()
print("90s listen on WiFi for DHCPv6 Solicit (toggle PS5 Wi-Fi or reboot now)...", flush=True)
_, txid, opts, src = wait_msg(sock, [DHCP6_SOLICIT], timeout=90, ra_interval=2)
if txid:
    print("SEEN Solicit from", src, flush=True)
else:
    print("NO Solicit in 90s — unplug LAN, use Wi-Fi trigger, check Npcap+scapy", flush=True)
'@
$tmp = Join-Path $PSScriptRoot '_sniff_dhcp6.py'
Set-Content -LiteralPath $tmp -Value $code -Encoding UTF8
& $py $tmp
Remove-Item $tmp -Force -ErrorAction SilentlyContinue
Read-Host 'Press Enter'