# ps5-luckfox-disc-poc

Always-on **Luckfox Pico (Plus)** on Ethernet: **Relapse (Blu-Point)** → optional **ps5-ddd-bypass** → **Payload Manager** on port **9021**.

| | |
|--|--|
| **Board** | Luckfox Pico / Pico Plus (RV1103), factory Buildroot with **ADB**, **`python3`**, **`eth0`** |
| **Console** | PS5 **7.00–13.60** (tested on **9.60**). Not for **14.42+** (Blu-Point patched). |
| **Firmware** | **`FW=auto`** (UDP discovery on the PS5). Optional **`FW_FALLBACK`** only if discovery runs while the console is off. |
| **PS5 MAC** | Learned from ARP, then stored in **`/oem/ps5-disc-fix/ps5-mac.lock`** (not shipped in this repo). |

## What runs on the Luckfox

After jailbreak, **`CHAIN`** in `luckfox/luckfox.conf` chooses the payload manifest:

| `CHAIN` | After Relapse |
|--------|----------------|
| **1** | Payload Manager only (`payloads.manifest.pldmgr-only`) |
| **2** | `ps5-ddd-bypass.elf` + Payload Manager (`payloads.manifest.ddd-pldmgr`) |

Details: [luckfox/CHAINS.md](luckfox/CHAINS.md).

Install path on the board: **`/oem/ps5-disc-fix`** (survives reboot; do not use `/opt` on factory images).

## Wiring & PS5 network

- USB-C → power (PS5 rear USB or charger)
- RJ45 → **PS5 LAN** (not the PC)
- PS5: manual IPv4 on the same `/24` as the Luckfox (default **PS5 `10.77.0.2`**, gateway **`10.77.0.1`** = Luckfox)

When the listener is up, **power-cycle the PS5** or toggle **wired** in Network settings. See [luckfox/TRIGGER.md](luckfox/TRIGGER.md).

**CHAIN=2** ships **Gl0ttis [ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass/releases)** (track **latest** via `luckfox/upstream.lock.json`). There is no **v1.1.2** tag upstream — current line is **v1.2.0+** (pairing / dismiss fixes). Manual update: `.\luckfox\sync-upstream.ps1` or `.\luckfox\fetch-ddd-bypass.ps1` (latest release).

**Auto-update (optional):** enable GitHub Actions **Sync upstream ELFs** (weekly PR when Gl0ttis / itsPLK publish new `.elf` releases). Source code (e.g. `blu-point/`) is still vendored — only release binaries are synced automatically unless you extend the lock file.

## Setup & deploy

1. Flash and network: **[luckfox/SETUP-LUCKFOX-PICO.md](luckfox/SETUP-LUCKFOX-PICO.md)** (SocToolKit, `luckfox.conf`, PS5 gateway).
2. From a PC with [Android platform-tools](https://developer.android.com/studio/releases/platform-tools) (`adb` on `PATH`):

```powershell
git clone https://github.com/Lithiumwow/ps5-luckfox-disc-poc.git
cd ps5-luckfox-disc-poc
adb devices
.\luckfox\push-disc-fix-adb.ps1
.\luckfox\verify-disc-fix.ps1
```

Optional: `.\luckfox\set-network-adb.ps1 -HostIp 10.77.0.1 -Ps5Ip 10.77.0.2` then `.\luckfox\restart-disc-fix-adb.ps1`.

**Log:** `adb shell tail -f /oem/ps5-disc-fix.log`  
**Status:** `adb shell sh /oem/ps5-disc-fix/status.sh`

### Relapse not starting / wrong offsets

1. In the log, check **`@@STATUS firmware_detected`** (good) vs **`@@STATUS firmware_fallback`** (PS5 was off during UDP discovery — Relapse used **`FW_FALLBACK`**, which may be wrong).
2. Power the PS5 on, restart the daemon, and confirm **`firmware_detected`** matches your system version (Settings → System → System Software).
3. If auto-detect is unreliable, set an explicit version in `luckfox/luckfox.conf`, e.g. **`FW=9.60`**, or set **`FW_FALLBACK=9.60`** to your real version (not a guess).
4. Wrong firmware usually fails before **`@@STATUS jailbroken`** — fix FW before chasing network issues.
5. MAC: first successful ARP writes **`ps5-mac.lock`**. To re-learn (new console or NIC), delete that file on the board: `adb shell rm /oem/ps5-disc-fix/ps5-mac.lock`.

## Credits

| Component | Upstream |
|-----------|----------|
| Blu-Point / Relapse | [Gl0ttis/ps5-blu-point](https://github.com/Gl0ttis/ps5-blu-point) |
| `ps5-ddd-bypass.elf` | [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass) (MIT) |
| `fix-disc-drive.py` | [maxjivi05/PS5-Tools](https://github.com/maxjivi05/PS5-Tools) |
| Payload Manager | [itsPLK/ps5-payload-manager](https://github.com/itsPLK/ps5-payload-manager) |
| Always-on pattern | [Andrew-dll/ps5-blu-point](https://github.com/Andrew-dll/ps5-blu-point) |

This repository is **packaging and Luckfox integration** only — not original exploit research.

## Disclaimer

Unstable jailbreak tooling. For hardware and firmware you own. A full PS5 power-off clears the DDD bypass until the chain runs again.