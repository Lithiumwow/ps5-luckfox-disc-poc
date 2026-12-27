# Auto-dismiss the DDD pairing dialog

The Luckfox / `fix-disc-drive` host **cannot** press Cross on the PS5. Only a **second ELF** loaded into the console after `ps5-ddd-bypass.elf` can close the system dialog.

## What this fork does today

Writes the three **Gl0ttis bypass** `.bss` flags (drive logic after you dismiss UI). Optional **auto-dismiss** slots exist in code but are **`0` in `fw_table`** until real offsets are known.

**9.60 test (Dec 2025):** `gate1+8` / `gate1+9` wrote successfully in the payload log but **did not** close the pairing modals — wrong bytes, not a Luckfox/Relapse failure.

**Next HW build:** `1.0.4-luckfox-dismiss23` — dismiss `gate1+2/+3`, also writes `+10/+11`, EMU before gates, double dismiss pass in one ELF, Luckfox re-sends DDD once after 2.5s (`DDD_REPEAT=1`). If modals still need Cross, offsets are still wrong and RE continues (virtual pad / upstream Gl0ttis).

After Relapse, **Payload Manager** may autoload **nanoDNS / KSTUFF** and show **extra toasts** — separate from the disc pairing dialog.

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

## Toasts vs dialog (why you only see pldmgr after pressing OK twice)

Sony draws **two full-screen ShellCore pairing modals** (each needs Cross/OK). **Payload Manager** and other jobs load **behind** those modals: their **toasts still run** in the notification layer, but you cannot see them until both modals are gone. That is normal stacking — not a broken jailbreak.

| Layer | What you see | Auto from DDD ELF? |
|-------|----------------|---------------------|
| Pairing modal ×2 | Full screen, blocks everything | **Not yet** — `gate1+8/+9` failed on 9.60 HW; trying `+2/+3` and `+10/+11` in luckfox builds |
| DDD bypass toast | Optional banner | Off on `*-luckfox*` builds |
| pldmgr / loader toasts | Corner notifications | Yes — they fire even while modals are up |

`DDD bypass: active` is a **notification toast** (like Y2JB’s `sceKernelSendNotificationRequest`). The **Register your disc drive** screens are **modals** — different UI path; kernel byte writes that work in the log are not guaranteed to close modals until the right offsets are found.