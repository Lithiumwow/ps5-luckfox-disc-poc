# ps5-ddd-bypass fork (Luckfox PoC)

Based on [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass) (MIT).

**Changes for Luckfox:** optional second dismiss `.bss` slots in source (table defaults `0` until upstream ships offsets); `VERSION=*-luckfox` skips the success toast.

**Build** (Linux + [ps5-payload-sdk](https://github.com/john-tornblom/ps5-payload-sdk)):

```sh
make PS5_PAYLOAD_SDK=/opt/ps5-payload-sdk VERSION=1.0.0-luckfox
```

Pairing UI still needs manual **Cross** until [Gl0ttis #1](https://github.com/Gl0ttis/ps5-ddd-bypass/issues/1).