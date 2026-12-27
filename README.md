# ps5-luckfox-disc-poc

Always-on **Luckfox Pico (Plus)** on Ethernet: **Relapse (Blu-Point)** → optional **ps5-ddd-bypass** → **Payload Manager** on port **9021**.

| | |
|--|--|
| **Board** | Luckfox Pico / Pico Plus (RV1103), factory Buildroot with **ADB**, **`python3`**, **`eth0`** |
| **Console** | PS5 **7.00–13.60** (tested on **9.60**). Not for **14.42+** (Blu-Point patched). |
| **Firmware** | **`FW=auto`** in `luckfox/luckfox.conf` (UDP discovery); **`FW_FALLBACK`** if the PS5 is off. |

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

The DDD **pairing dialog** still needs manual **Cross** until [Gl0ttis/ps5-ddd-bypass#1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1) ships auto-close in upstream.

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

## Storage (64 MB flash?)

Rough install size under **`/oem/ps5-disc-fix`**: about **4–5 MiB** (Blu-Point tree, Python orchestrator, DDD ELF, Payload Manager ELF, scripts). Logs grow over time on the same partition.

- **Luckfox Pico Plus** boards usually ship with **128 MB** SPI NAND — comfortable for this PoC.
- **64 MB** NAND variants exist on some Pico SKUs; the **factory rootfs** uses most of the chip. This PoC still fits if your image leaves enough **`/oem`** free. After deploy, check: `adb shell df -h /oem`.
- Requirements beyond space: image must include **`python3`**, **`adb`**, and **`/oem/usr/ko/ipv6.ko`** (not the PPPwn-only Luckfox image).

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