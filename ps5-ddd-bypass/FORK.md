# ps5-ddd-bypass fork (Luckfox PoC)

Based on [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass) (MIT).

**Change:** `dismiss_bss` + `dismiss_bss2` — two optional ShellCore `.bss` bytes for the register prompt and the follow-up pairing UI (Sony’s two-step flow). Same `set_byte` path as the three bypass gates. Luckfox builds use `VERSION=*-luckfox` which also skips the success toast (`LUCKFOX_NO_SUCCESS_TOAST`).

**Today:** both dismiss slots are `0` on every FW row (offsets not public). Fill **9.60** (or your FW) from RE or [Gl0ttis #1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1) when available.

**Build** (Linux + [ps5-payload-sdk](https://github.com/john-tornblom/ps5-payload-sdk)):

```sh
make PS5_PAYLOAD_SDK=/opt/ps5-payload-sdk VERSION=1.0.0-luckfox
cp ps5-ddd-bypass.elf ..  # deploy via luckfox push
```

This is **not** Y2JB-style toast clearing: the modal needs a ShellCore state flag or equivalent RE, not `/dev/notification0`.