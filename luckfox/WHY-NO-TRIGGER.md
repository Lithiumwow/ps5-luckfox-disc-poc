# Why auto-inject does or does not trigger

This is a **direct** Luckfox RJ45 ↔ PS5 **LAN port** setup, not home Wi‑Fi through a router.

## Required chain (all must pass)

| Step | What | How to verify |
|------|------|----------------|
| 1 | Daemon running | `adb shell ps w \| grep ps5-disc-fix-da` → **one** line |
| 2 | Listener up | Log: `@@STATUS waiting_dhcpv6` (not stuck on “Waiting for Ethernet link” in a loop) |
| 3 | **PHY link** | `adb shell cat /sys/class/net/eth0/carrier` → **1** |
| 4 | Luckfox IP | `ip addr show eth0` → `10.77.0.1/24` |
| 5 | PS5 manual LAN | IP **10.77.0.2**, mask /24, gateway **10.77.0.1** |
| 6 | **Trigger** | Full **power off** PS5 → power on (or wired off/on in settings) |
| 7 | Exploit sees DHCPv6 | Log: `@@STATUS solicit_seen` → `@@STATUS jailbroken` |

If step 3 is **0**, the kernel sees **no cable/link**. No software change can receive DHCPv6 from the PS5 until that reads **1**.

## Boot / OEM (why it “stopped after reboot”)

Luckfox **RkLunch** runs **`/oem/usr/etc/init.d/S??*`**, not `/etc/init.d` (those files often lose `+x` or are empty after reboot).

- Canonical copies: `/oem/ps5-disc-fix/init/S98*` and `S99*`
- Installed on boot path: `/oem/usr/etc/init.d/` via `ensure-autostart.sh`
- Repair after power cycle: `adb shell sh /oem/ps5-disc-fix/ensure-autostart.sh`

## Past log patterns on your board

- **`carrier=1` + `waiting_dhcpv6`** → listener was fine; you still must **power-cycle** the PS5 for Solicit.
- **`listener exited rc=137`** → two listeners at once (fixed: `killall` + single listener lock).
- **`ps5-ddd-bypass.elf (110872 bytes)`** → old DDD; no Gl0ttis auto-dismiss. Current build: **135992** bytes.

## One-line health check

```bash
adb shell 'cat /sys/class/net/eth0/carrier; tail -5 /oem/ps5-disc-fix.log'
```

`carrier=1` and `waiting_dhcpv6` → power-cycle the PS5.