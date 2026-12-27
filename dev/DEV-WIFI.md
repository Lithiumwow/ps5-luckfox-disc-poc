# Wi‑Fi dev loop (find dismiss offsets before Luckfox)

Use your **PC on Wi‑Fi** to run Relapse + DDD while we try **gate1+N** dismiss bytes. Once a pair closes **both** pairing modals on your firmware, bake the offsets into `fw_table` and push to Luckfox.

## PS5 setup (one time per network)

1. **Disconnect the PS5 from the Luckfox RJ45** (use Wi‑Fi only for this test).
2. **Settings → Network → Wi‑Fi → your SSID → Advanced → Manual IP** (same LAN as the PC):
   - IP, mask, gateway, DNS — note the **IP** and keep it fixed.
3. **IPv6**: leave enabled if you already use it; `fix-disc-drive.py` on Windows will enable the adapter’s IPv6 binding if needed.

## PC setup

1. **Administrator PowerShell** (firewall rule for UDP 547).
2. Copy `dev/wifi-dev.conf.example` → `dev/wifi-dev.local.conf` and set `PS5_IP`, `PS5_MAC`, `FW=9.60`.
3. `PS5_PAYLOAD_SDK` must be set for WSL builds (see `dev/build-dismiss-dev.ps1`).

## Dismiss offset hunt (one byte per ELF)

1. **Once per PS5 boot:** run Relapse → sends **`dev-bypass-only`** `ps5-ddd-bypass.elf` (three Gl0ttis gates, **no** dismiss tries). Use `RUN-EXPLOIT.bat` after `.\dev\build-bypass-only.ps1`.
2. **While still jailbroken** (before power-off): for each candidate `N`:
   ```powershell
   .\dev\build-slot-probe.ps1 -Slot N
   .\dev\send-probe-slot.ps1 -Slot N
   ```
   Each **probe ELF** only writes **`gate1+N = 0x01`**. You say **cleared** or **no**; then try `N+1` — **no second Relapse** until you reboot the PS5.

## Commands

**Preflight** (admin — checks scapy, Wi‑Fi adapter, exploit smoke start):

```powershell
.\dev\preflight-wifi.ps1
```

Or double‑click **`dev\Start-WiFi-Relapse.bat`** (auto‑elevates, preflight, then listener).

**Build a dismiss candidate** (`gate1+S1`, `gate1+S2` on all firmware rows still use 9.60 detection):

```powershell
cd d:\Playstation5Backportproject\ps5-luckfox-disc-poc
.\dev\build-dismiss-dev.ps1 -S1 2 -S2 3
# optional also try +10/+11:
.\dev\build-dismiss-dev.ps1 -S1 2 -S2 3 -Wide
```

**Run Relapse from the PC** (you trigger the PS5 after it starts listening):

```powershell
.\dev\run-relapse-wifi.ps1
```

Or **build + run** one candidate:

```powershell
.\dev\try-dismiss-slots.ps1 -S1 4 -S2 5
```

When the script says to listen: **full power‑off the PS5**, press Enter, **power on** — or **disconnect/reconnect Wi‑Fi** in network settings (see `TRIGGER.md`).

## What to report

For each `S1`/`S2` pair:

- Did **both** full‑screen pairing OK dialogs close without Cross?
- Payload / host log lines: `dev auto-dismiss (1/2)`, `(2/2)`, `SUCCESS`.

When a pair works, we set `dismiss_bss` / `dismiss_bss2` in `ps5-ddd-bypass/src/main.c`, rebuild `VERSION=*-luckfox*`, and run `luckfox\push-disc-fix-adb.ps1`.

## Slot candidates (9.60 `gate1 = 0x1F13EEB`)

| Try order | S1 | S2 | Notes |
|-----------|----|----|--------|
| 1 | 2 | 3 | Table slots before cancel (+7) |
| 2 | 10 | 11 | Further table slots |
| 3 | 4 | 5 | Mid table |
| 4 | 8 | 9 | Log OK on HW but UI unchanged (baseline) |

See `ps5-ddd-bypass/tools/dismiss_RE_NOTES.md` for static RE notes.