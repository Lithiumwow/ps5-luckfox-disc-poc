# DDD pairing UI / notification auto-dismiss RE

## Confirmed on 9.60 hardware (v1.0.1-luckfox-dismiss)

| Action | Result |
|--------|--------|
| Gl0ttis gates `gate1+0`, `+1`, `+7` | OK — drive bypass logic |
| `gate1+8`, `gate1+9` write `0x01` + readback OK | **Pairing modals unchanged** |
| Wi-Fi probes `gate1+0..+12` single byte (Dec 2025) | **Modals unchanged** |
| Pairs `+2/+3`, `+8/+9`, `+10/+11`, `+4/+5`, `+2/+8`, `+3/+9` @ `0x01` | **Modals unchanged** |
| Pairs `+2/+3`, `+8/+9` @ `0x00` (clear) | **Modals unchanged** |

**Conclusion (9.60):** Sony’s consecutive `gate1+N` DDD descriptor bytes are **not** “close pairing modal” flags. Gl0ttis `+0/+1/+7` still valid for **drive logic after manual OK**. Auto-clear needs another mechanism (modal `.bss`, UI worker, or synthetic Cross).

So +8/+9 are **not** “close dialog” flags (likely other DDD state-machine bytes in Sony’s descriptor table).

## Retry build

`gate1+8` / `gate1+9` re-enabled per user retest. If UI still stuck → next candidates below.

## Next offset hypotheses (9.60 `gate1 = 0x1F13EEB`)

| Priority | Slots | RVA (9.60) | Rationale |
|----------|-------|------------|-----------|
| A | `+2`, `+3` | `0x1F13EED`, `0x1F13EEE` | Same table; adjacent state before cancel (+7) |
| B | `+10`, `+11` | `0x1F13EF5`, `0x1F13EF6` | Further table slots (11.00 has handlers `0x1c3a6a8`, `0x1c0aaf0`) |
| C | Outside cluster | TBD | `checkDddPairingStatus` / `workerForOpenDialog` — separate `.bss` for modal visibility |
| D | Value not `0x01` | — | Some flags clear on `0` (test only after static proof) |
| E | Order / timing | — | Dialog already open; may need dismiss **before** gates or a **second** ELF after UI paints |

## Static strings to trace (11.00 ShellCore; map by sig for 9.60)

- `[DDD][ShellCoreConfig] checkDddPairingStatus()`
- `workerForOpenDial` / `modal_msg` / `OpenDialog`
- `unpaired.` / `shutdownDdd()` / `IsNeedShutdownDdd`

Run: `python tools/shellcore_ddd_re.py <elf> <gate1_hex>` and `python tools/dismiss_scan_candidates.py <elf> <gate1_hex>`.

## UI stacking (user report)

Pairing **modals** sit on top; **pldmgr / loader toasts** run underneath until both OK screens are cleared manually. That is not “missing notifications” — the modal layer blocks them.

## Not fixable from DDD ELF alone

- Payload Manager autoload toasts (nanoDNS, KSTUFF) — separate layer; Luckfox can `--delay-manifest` so they appear after you dismiss modals (does not replace auto-OK).

## Upstream

Watch [Gl0ttis/ps5-ddd-bypass#1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1).