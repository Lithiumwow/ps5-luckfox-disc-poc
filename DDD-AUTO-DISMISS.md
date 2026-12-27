# Auto-dismiss the DDD pairing dialog

The Luckfox / `fix-disc-drive` host **cannot** press Cross on the PS5. Only a **second ELF** loaded into the console after `ps5-ddd-bypass.elf` can close the system dialog.

## What `ps5-ddd-bypass` does today (Gl0ttis)

Writes three **SceShellCore `.bss` flags** so pairing checks pass **after** you press OK. It does not close the modal. Upstream: [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass).

**Feature request:** [issue #1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1) — owner replied they plan to **auto-close the dialog** in a future release. Watch that repo; when a build ships, replace `ps5-ddd-bypass/ps5-ddd-bypass.elf` and redeploy.

## Ways to automate OK (research)

| Approach | Fits Luckfox chain? | Notes |
|----------|---------------------|--------|
| More `.bss` flags in ShellCore (Gl0ttis) | **Yes** — same kernel path as DDD bypass | Best fit; wait for upstream or community offsets per FW |
| Virtual pad + Cross (Ghostpad / OmniPad) | **Maybe** | Patches `libScePad` in ShellCore; often needs **kstuff** + FW-specific bytes; heavy |
| `turnOffBdDrive` code patch (dn3305) | **13.60 only** | Still needs manual OK; keeps drive up after OK |
| Host / Luckfox script | **No** | No UI or controller channel |

## Hook in this repo

If you have a helper ELF (from Gl0ttis or your own build), place it at:

`payloads/ddd-auto-dismiss.elf`

`fix-disc-drive.py` sends it **~1.5s after** DDD bypass, **before** pldmgr. Log: `@@STATUS ddd_auto_dismiss_sent`.

Without that file you get `@@STATUS ddd_sent_manual_ok` — one Cross on the pairing screen.

## Toasts vs dialog

`DDD bypass: active` is a **notification toast** (like Y2JB’s `sceKernelSendNotificationRequest`). It fades on its own. The **Register your disc drive** screen is a **ShellCore modal** — different layer; clearing toasts does not dismiss it.