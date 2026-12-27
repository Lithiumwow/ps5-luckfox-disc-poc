# Luckfox Pico Plus — flash, network IP, restart

Board: **Luckfox Pico Plus** (Rockchip **RV1103**), **USB** to PC (ADB), **RJ45** to PS5 LAN (not the PC).

This PoC runs **Blu-Point Relapse + ps5-ddd-bypass** on the board (`/oem/ps5-disc-fix` — do **not** use `/opt`; factory images may wipe it on reboot). Default subnet: **Luckfox `10.77.0.1`**, **PS5 `10.77.0.2`**, mask **/24**.

---

## 1. Flash the board (first time or recovery)

### Do not flash the wrong image

| Image | Use for PS5 Disc-Fix? |
|-------|------------------------|
| [PPPwn-Luckfox](https://github.com/0x1iii1ii/PPPwn-Luckfox) | **No** — PS4 PPPoE only; no Python / Blu-Point |
| **Luckfox factory / Buildroot with ADB + `python3` + `eth0`** | **Yes** — what this repo expects |

If your board already shows up in `adb devices` and `python3` works on-device, **skip reflashing** and go to [§2](#2-deploy-ps5-disc-fix-from-pc).

### Enter flash mode (Rockusb)

1. **USB-C Luckfox → PC** (avoid bad hubs).
2. **Hold BOOT**, plug USB (or plug while holding BOOT), **release BOOT**.
3. Windows Device Manager: **Rockusb** (`VID_2207`), not a normal network adapter.

### Flash with SocToolKit

1. Install **[Luckfox SocToolKit](https://wiki.luckfox.com/Luckfox-Pico-RV1106/Getting-Started/Image-flashing/)** and the Rockchip USB driver (same wiki page).
2. Open SocToolKit → select chip **RV1103** (Pico / Pico Plus / Pico Pro family — match your board label).
3. Choose the **correct `.img` / unpack folder** for your board (official Luckfox image or your saved backup).  
   **Requirement for this repo:** after boot, `adb devices` must list the board and `adb shell python3 -V` must work.
4. **Search path** → image folder → **Download / flash**.
5. When finished, **unplug USB**, then power normally (**do not** hold BOOT).

### Normal boot (daily use)

- Power from **USB** (PS5 rear port or charger). **Do not** hold BOOT.
- **Ethernet** cable: Luckfox **RJ45 ↔ PS5** LAN port only.
- Plug **USB** into PC when you want to run `adb` or push updates.

---

## 2. Deploy ps5-disc-fix from PC

From the repo root on **Windows** (PowerShell):

```powershell
cd ps5-luckfox-disc-poc   # repo root after git clone

adb devices

.\luckfox\push-disc-fix-adb.ps1
.\luckfox\verify-disc-fix.ps1
```

This installs `/oem/ps5-disc-fix`, enables **S98** (IPv6 + static `eth0`) and **S99** (always-on daemon), and restarts the service.

Log: `/oem/ps5-disc-fix.log`  
Status: `adb shell sh /oem/ps5-disc-fix/status.sh`

---

## 3. Change IP addresses

Blu-Point expects the **Luckfox** on the same **/24** as the PS5, with the PS5 using **manual** IPv4 and **gateway = Luckfox IP**.

### 3a. Edit config (on PC, then push)

Edit `luckfox/luckfox.conf` in this repo:

```ini
IFACE=eth0
HOST_IP=10.77.0.1    # Luckfox — also PS5 "Default gateway"
PS5_IP=10.77.0.2     # PS5 manual IP (must match console settings)
FW=auto              # UDP discovery → blu-point Relapse offsets
FW_FALLBACK=         # Only if discovery runs while PS5 is off — set to your real version
PS5_MAC=             # Leave empty; ARP learn → ps5-mac.lock (override only if needed)
```

Example alternate subnet (both sides must agree):

```ini
HOST_IP=192.168.50.1
PS5_IP=192.168.50.2
```

Re-deploy so the board gets the file:

```powershell
.\luckfox\push-disc-fix-adb.ps1
```

Or apply network only without full push:

```powershell
.\luckfox\set-network-adb.ps1 -HostIp 10.77.0.1 -Ps5Ip 10.77.0.2 -Firmware 9.60
```

### 3b. Match the PS5 (required)

On the console: **Settings → Network → Settings → Set Up Internet Connection → LAN → Manual**

| Field | Value |
|--------|--------|
| IP address | Same as `PS5_IP` in `luckfox.conf` (e.g. `10.77.0.2`) |
| Subnet mask | `255.255.255.0` |
| Default gateway | Same as `HOST_IP` (e.g. `10.77.0.1`) |
| DNS | Optional; `10.77.0.1` or `8.8.8.8` |

Save. A **full power off** (not rest mode) after changing IPs is a good idea.

### 3c. Edit config on the board only (ADB)

```powershell
adb shell "vi /oem/ps5-disc-fix/luckfox.conf"
# or pull, edit locally, push:
adb pull /oem/ps5-disc-fix/luckfox.conf .
# edit luckfox.conf, then:
adb push luckfox.conf /oem/ps5-disc-fix/luckfox.conf
```

Then [restart](#4-restart-network-and-disc-fix-service) (step 4).

---

## 4. Restart network and disc-fix service

After **any** IP or config change, restart the guard + daemon:

```powershell
.\luckfox\restart-disc-fix-adb.ps1
```

Manual equivalents on the board:

```sh
/oem/ps5-disc-fix/eth0-ps5-guard.sh
/etc/init.d/S98ps5-disc-fix-ipv6 start
/etc/init.d/S99ps5-disc-fix restart
```

Full **Luckfox reboot**:

```powershell
adb reboot
```

After reboot, **S99** starts automatically when `eth0` has link (PS5 powered + cable).

Check:

```powershell
adb shell sh /oem/ps5-disc-fix/status.sh
adb shell "ip -4 addr show eth0; cat /sys/class/net/eth0/carrier"
```

`carrier=1` means Ethernet sees the PS5 link.

---

## 5. Trigger the chain (reminder)

With the daemon running, see **`luckfox/TRIGGER.md`**: cold-boot PS5 or disconnect/reconnect wired while the log shows `waiting_dhcpv6`.

---

## Troubleshooting

| Symptom | Check |
|---------|--------|
| `adb devices` empty | Normal boot (not Rockusb); USB cable/port; driver |
| Rockusb only, no ADB | Flash incomplete or wrong image; reflash §1 |
| `carrier=0` | Cable Luckfox RJ45 ↔ PS5; PS5 powered |
| Relapse never sees Solicit | PS5 manual IP/gateway; full power cycle; see `luckfox/TRIGGER.md` |
| `python3` missing on board | Wrong firmware image for this PoC |
| `luckfox.conf` or `*.sh` **0 bytes** | Re-run `.\luckfox\push-disc-fix-adb.ps1` — install lives under **`/oem/ps5-disc-fix`** (old `/opt` gets wiped on reboot; never use `sed -i` on device) |
| Log: `accept_ra` / IPv6 crash | `adb shell insmod /oem/usr/ko/ipv6.ko` then `.\luckfox\restart-disc-fix-adb.ps1` |

Verify: `adb shell "wc -c /oem/ps5-disc-fix/luckfox.conf /oem/ps5-disc-fix/run-disc-fix-luckfox.sh"` (expect **~400+** and **~1.5k+**, not 0).