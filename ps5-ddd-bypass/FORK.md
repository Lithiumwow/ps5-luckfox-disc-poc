# ps5-ddd-bypass fork (Luckfox PoC)

Based on [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass) (MIT).

**Change:** `fw_entry.dismiss_bss` — optional fourth ShellCore `.bss` byte (same `set_byte` / `kernel_proc_copyin` path as the three bypass flags). When non-zero, written after the EMU flag so **one ELF** can close the pairing UI without a second payload.

**Today:** all `dismiss_bss` are `0` (offsets not public). [Gl0ttis #1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1) tracks auto-close upstream — merge their offsets into `fw_table[]` when released.

**Build** (Linux + [ps5-payload-sdk](https://github.com/john-tornblom/ps5-payload-sdk)):

```sh
make PS5_PAYLOAD_SDK=/opt/ps5-payload-sdk VERSION=1.0.0-luckfox
cp ps5-ddd-bypass.elf ..  # deploy via luckfox push
```

This is **not** Y2JB-style toast clearing: the modal needs a ShellCore state flag or equivalent RE, not `/dev/notification0`.