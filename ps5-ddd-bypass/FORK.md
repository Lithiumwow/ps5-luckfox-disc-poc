# ps5-ddd-bypass in this repo

**Shipped binary:** official [Gl0ttis/ps5-ddd-bypass](https://github.com/Gl0ttis/ps5-ddd-bypass) release (**v1.1.1** as of Dec 2025; supersedes the **v1.1.0** tag Gl0ttis pointed users at).

**v1.1.x highlights (upstream):**

- BD drive power check before bypass
- `DddRequestMount()` — mount disc without eject/reinsert
- **Auto-dismiss** pairing UI via `DialogManager.CloseAndClearAllMenus()` in SceShellUI (no per-FW dismiss `.bss` brute force)

**Refresh from GitHub (PC):**

```powershell
.\luckfox\fetch-ddd-bypass.ps1              # default v1.1.1
.\luckfox\fetch-ddd-bypass.ps1 -Tag v1.1.1
```

Then `.\luckfox\push-disc-fix-adb.ps1`.

The **`src/`** tree here is an older Luckfox fork (toast/dismiss experiments). **CHAIN=2 uses `ps5-ddd-bypass.elf` only** — not a local rebuild unless you choose to.

License: MIT — see `LICENSE`.