# ps5-luckfox-disc-poc

Proof of concept: **Luckfox Pico Plus** on Ethernet acts as an always-on host for

**Relapse (Blu-Point)** → **ps5-ddd-bypass** → **Payload Manager** (`pldmgr` on `:9021`).

Board: Luckfox Pico Plus, factory Buildroot with ADB (RV1103, `eth0`).  
Console: PS5 **7.00–13.60** (PoC exercised on **9.60**). Not for 14.42+ (Blu-Point patched).  
Luckfox default **`FW=auto`** (UDP discovery); see **`FW_FALLBACK`** in `luckfox/luckfox.conf`.

## Post-jailbreak chain (Luckfox)

Set **`CHAIN`** in `luckfox/luckfox.conf` before push:

| Option | `CHAIN` | After Relapse |
|--------|---------|----------------|
| **1** | `1` | Payload Manager only |
| **2** | `2` | `ps5-ddd-bypass.elf` + Payload Manager (disc fix) |

Details: **[luckfox/CHAINS.md](luckfox/CHAINS.md)**.

## Wiring

- USB-C → power (PS5 rear USB or charger)
- RJ45 → PS5 LAN port (not the PC)
- PS5 network: manual **10.77.0.2 /24**, gateway **10.77.0.1**, DNS optional

With the listener running, **power-cycle the PS5** or **disconnect/reconnect wired** in Network settings. See `TRIGGER.md` (Test Internet alone is unreliable).

Pairing dialog: still **manual Cross** until Gl0ttis ships auto-close ([issue #1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1)) or you add `payloads/ddd-auto-dismiss.elf` — see `DDD-AUTO-DISMISS.md`.

## Luckfox setup (flash, IP, restart)

Full steps: **[luckfox/SETUP-LUCKFOX-PICO.md](luckfox/SETUP-LUCKFOX-PICO.md)** — SocToolKit flash, `luckfox.conf` (`HOST_IP` / `PS5_IP`), PS5 manual gateway, restart.

Quick helpers (USB ADB, normal boot):

```powershell
.\luckfox\set-network-adb.ps1 -HostIp 10.77.0.1 -Ps5Ip 10.77.0.2 -Firmware 9.60
.\luckfox\restart-disc-fix-adb.ps1
```

## Wi‑Fi dev (dismiss tuning before Luckfox)

Run Relapse from your **PC on Wi‑Fi** to try `gate1+N` dismiss offsets without flashing the board: **[dev/DEV-WIFI.md](dev/DEV-WIFI.md)**.

## PC deploy (one time)

```powershell
adb devices
.\luckfox\push-disc-fix-adb.ps1    # installs /oem/ps5-disc-fix + init.d autostart
.\luckfox\verify-disc-fix.ps1      # must pass before you rely on it
```

Autostart: waits for `eth0` link, loads `ipv6.ko`, keeps static **10.77.0.1**, runs `fix-disc-drive.py --always-on`.

Log: `/oem/ps5-disc-fix.log` — status: `adb shell sh /oem/ps5-disc-fix/status.sh`

## Credits

| Component | Upstream |
|-----------|----------|
| Blu-Point / Relapse DHCPv6 exploit | [Gl0ttis/ps5-blu-point](https://github.com/Gl0ttis/ps5-blu-point) |
| `ps5-ddd-bypass.elf` | [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass) (MIT, see `ps5-ddd-bypass/LICENSE`) |
| `fix-disc-drive.py` orchestration | [maxjivi05/PS5-Tools](https://github.com/maxjivi05/PS5-Tools) |
| `pldmgr_v0.6.6.elf` | [itsPLK/ps5-payload-manager](https://github.com/itsPLK/ps5-payload-manager) |
| Always-on / daemon idea | [Andrew-dll/ps5-blu-point](https://github.com/Andrew-dll/ps5-blu-point) (`linux/`) |

**This repo:** Luckfox-specific init, `eth0` guard (factory `udhcpc` + `ipv6.ko`), ADB push, and preflight scripts — packaging only, not original exploit research.

## Disclaimer

Unstable by nature of jailbreak tooling. For consoles and firmware you own. A full PS5 power-off clears the DDD bypass; run the chain again when needed.