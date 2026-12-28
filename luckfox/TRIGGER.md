# When does the exploit actually run?

Blu-Point only starts on a **fresh DHCPv6 Solicit**. That is not the same as “the network works.”

## Reliable triggers (use one)

1. **Best:** Listener running (`/oem/ps5-disc-fix.log` shows `waiting_dhcpv6`). **Full power off** the PS5, then power on.
2. **Good:** Settings → Network → turn **wired** off, then on again, while the listener is up.
3. **Test Internet Connection** — works when **`FIRE_ON_RENEW=1`** (default on Luckfox): stage 2 fires on **Renew/Rebind**, not only Solicit.

## PS5 LAN (default)

| Field | Value |
|-------|--------|
| IP | 10.77.0.2 |
| Mask | 255.255.255.0 |
| Gateway | 10.77.0.1 |
| DNS | 10.77.0.1 (optional) |

## Log markers

| Line | Meaning |
|------|---------|
| `@@STATUS waiting_dhcpv6` | Listening |
| `@@STATUS solicit_seen` | Chain started |
| `@@STATUS jailbroken` | Relapse done |
| `@@STATUS chain_complete` | Payload manifest sent |

After jailbreak, avoid **Test Internet** until you power-cycle the PS5 (Blu-Point upstream warning).