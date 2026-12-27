# Luckfox post-jailbreak chain options

Set **`CHAIN`** in `luckfox.conf` on the board (or in the copy under `luckfox/luckfox.conf` before push).

**Firmware:** default **`FW=auto`** — before each chain run, `fix-disc-drive.py` uses **`blu-point/ps5_firmware.py`** (same **UDP 9302 SRCH** / `system-version` parse as PS5-Tools netinfo), then checks the version exists in **`offsets.py` (SCENET + KERNEL)** and **`chains/relapse_offsets.py`** — the same tables **`exploit.py --firmware`** loads for Relapse. If discovery fails (console off), **`FW_FALLBACK`** is used when set in `luckfox.conf`; otherwise the run fails until the PS5 is on or you set **`FW=`** explicitly. The **DDD bypass ELF** (CHAIN=2) still auto-detects firmware on-console from ShellCore signatures (kstuff-style post-jb path).

| `CHAIN` | After Relapse (Blu-Point) | Use when |
|--------|---------------------------|----------|
| **1** | **Payload Manager** only (`pldmgr` on `:9021`) | Homebrew / loaders only; no disc-drive pairing bypass |
| **2** | **`ps5-ddd-bypass.elf`** (Gl0ttis **v1.1.1**) then **Payload Manager** | DDD bypass + auto-dismiss pairing UI + mount trigger ([release notes](https://github.com/Gl0ttis/ps5-ddd-bypass/releases)) |

Manifests:

- `payloads.manifest.pldmgr-only` — option 1  
- `payloads.manifest.ddd-pldmgr` — option 2 (default)

Redeploy after changing `CHAIN`:

```powershell
.\luckfox\set-network-adb.ps1   # optional: edit luckfox.conf CHAIN=1 or 2
.\luckfox\push-disc-fix-adb.ps1
.\luckfox\restart-disc-fix-adb.ps1
```

Build DDD ELF before push if you use **CHAIN=2**:

```bash
# WSL: make BYPASS_ONLY=1 in ps5-ddd-bypass, or use shipped ps5-ddd-bypass.elf
```