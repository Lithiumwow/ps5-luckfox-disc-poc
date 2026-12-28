# When does the exploit actually run? (INJECT_MODE=auto)

Luckfox ships **`INJECT_MODE=auto`**: Blu-Point needs a **fresh DHCPv6 Solicit** (not “internet works”).

## Triggers (use one)

1. **Best:** Log shows `@@STATUS waiting_dhcpv6`. **Full power off** the PS5, then power on.
2. **Good:** Settings → Network → turn **wired** off, then on again, while the listener is up.

For **`INJECT_MODE=test_connection`** (optional later): use **Test Internet Connection** instead — different exploit profile; not the default auto path.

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