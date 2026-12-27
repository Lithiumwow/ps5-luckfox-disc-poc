# When does the exploit actually run?

Blu-Point only starts on a **fresh DHCPv6 Solicit**. That is not the same as “the network works.”

## Reliable triggers (use one)

1. **Best:** Luckfox listener already running (`/oem/ps5-disc-fix.log` shows `waiting_dhcpv6`). **Full power off** the PS5, then power on. Boot brings link up and Solicit.
2. **Good:** Settings → Network → turn the **wired connection off**, then **on** again (re-associate), while the listener is up.
3. **Weak:** “Test Internet Connection” — only helps if the console has **no** active DHCPv6 lease. If it already talked to the rogue server or held state, the PS5 sends **Renew/Rebind**, which your chain may ignore. Do not spam this expecting Solicit.

## PS5 LAN (manual)

| Field | Value |
|-------|--------|
| IP | 10.77.0.2 |
| Mask | 255.255.255.0 |
| Gateway | 10.77.0.1 |
| DNS | 10.77.0.1 (Andrew-dll / Blu-Point docs) |

## How to know what happened

On the Luckfox (ADB):

```bash
adb shell sh /opt/ps5-disc-fix/status.sh
# or
adb shell tail -f /oem/ps5-disc-fix.log
```

Log markers:

| Line | Meaning |
|------|---------|
| `@@STATUS waiting_dhcpv6` | Listening; trigger with power-cycle or reconnect wired |
| `@@STATUS solicit_seen` | PS5 sent Solicit; chain started |
| `@@STATUS jailbroken` | `RELAPSE: DONE` |
| `@@STATUS chain_complete` | DDD + manifest ELFs sent |

After jailbreak, **do not** run Test Internet on the PS5 until you power-cycle — the net stack is dirty until then (Blu-Point upstream warning).

## Faster chain (optional)

Pull newer `blu-point/` from [Gl0ttis/ps5-blu-point](https://github.com/Gl0ttis/ps5-blu-point) `main` (v1.1+ single-exchange tuning). This PoC vendors a snapshot; upgrading cuts ~10–20s after Solicit.