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

## One ELF (preferred)

Edit and rebuild `ps5-ddd-bypass/` in this repo — see `ps5-ddd-bypass/FORK.md`. The fork adds **`dismiss_bss` + `dismiss_bss2`** (register prompt + second pairing screen). Luckfox-built ELF (`VERSION=…-luckfox`) also omits the **“DDD bypass: active”** toast so you are not stuck clearing two modals plus a banner.

`fix-disc-drive.py` still supports optional `payloads/ddd-auto-dismiss.elf` only if you keep using the stock Gl0ttis binary without rebuilding.

## Toasts vs dialog

`DDD bypass: active` is a **notification toast** (like Y2JB’s `sceKernelSendNotificationRequest`). It fades on its own. The **Register your disc drive** screen is a **ShellCore modal** — different layer; clearing toasts does not dismiss it.