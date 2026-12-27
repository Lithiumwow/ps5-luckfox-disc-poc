#!/usr/bin/env python3
"""Emit dismiss_bss / dismiss_bss2 (gate1+8, gate1+9) from ShellCore DDD tables.

Sony stores DDD state in consecutive .bss bytes at gate1..gate1+N. Gl0ttis uses
+0 (shutdownDdd), +1 (emu), +7 (pairing cancel). Table slots +8/+9 write OK on 9.60
hardware but did not close pairing UI (see dismiss_RE_NOTES.md). Next: +2/+3, +10/+11,
or modal path outside this cluster.
"""
from __future__ import annotations

import struct
import sys
from pathlib import Path

# Gl0ttis mapbase RVAs (from ps5-ddd-bypass src/main.c)
FW_TABLE = """
7.00  0x1B09431 0x1DAA1A9
7.01  0x1B09941 0x1DAA1A9
7.20  0x1B09215 0x1DAA1A9
7.40  0x1B15FFC 0x1DB61A9
7.60  0x1B1A3A7 0x1DBA1A9
7.61  0x1B1A703 0x1DBA1A9
8.00  0x1B81210 0x1E324D9
8.20  0x1B8EFD9 0x1E3E4D9
8.40  0x1B8E90E 0x1E3E4D9
8.60  0x1B92E52 0x1E424D9
9.00  0x1B9FD5D 0x1F07ECB
9.20  0x1B9FAF2 0x1F07ECB
9.40  0x1BA0192 0x1F07ECB
9.60  0x1BA8B55 0x1F13EEB
10.00 0x1BA865F 0x1F1385D
10.01 0x1BA83A9 0x1F1385D
10.20 0x1BACCDB 0x1F1B86D
10.40 0x1BACF9D 0x1F1B89D
10.60 0x1BB1272 0x1F1F89D
11.00 0x1C3565C 0x1FAFEEF
11.20 0x1C35A63 0x1FB3EEF
11.40 0x1C3592F 0x1FB3EEF
11.60 0x1C3E7BB 0x1FBBEEF
12.00 0x1C56C52 0x1FD804F
12.02 0x1C56FF4 0x1FD804F
12.20 0x1C56D9E 0x1FD804F
12.40 0x1C56EE7 0x1FD804F
12.60 0x1C5FF95 0x1FE008F
12.70 0x1C5FEA1 0x1FE008F
13.00 0x1D58BFE 0x20E811F
13.20 0x1D61847 0x20F411F
13.60 0x1D61930 0x20F411F
""".strip()

DISMISS_REL = (8, 9)
ENTRY_STRIDE_QWORDS = 6


def parse_fw() -> list[tuple[str, int, int]]:
    rows: list[tuple[str, int, int]] = []
    for line in FW_TABLE.splitlines():
        ver, _sig, gate = line.split()
        rows.append((ver, int(_sig, 16), int(gate, 16)))
    return rows


def find_ddd_table_base(data: bytes, gate1: int) -> int | None:
    """File offset of descriptor table (gate1 at +0, gate1+1 at entry 1)."""
    for i in range(0, len(data) - 8, 8):
        if struct.unpack_from("<Q", data, i)[0] != gate1:
            continue
        if struct.unpack_from("<Q", data, i + 48)[0] == gate1 + 1:
            return i
    return None


def verify_slots(elf: Path, gate1: int) -> list[tuple[int, int]]:
    data = elf.read_bytes()
    base = find_ddd_table_base(data, gate1)
    if base is None:
        return []
    out: list[tuple[int, int]] = []
    for slot in DISMISS_REL:
        d = slot * ENTRY_STRIDE_QWORDS
        bss = struct.unpack_from("<Q", data, base + d * 8)[0]
        handler = struct.unpack_from("<Q", data, base + (d + 3) * 8)[0]
        out.append((bss, handler))
    return out


def main() -> None:
    shell_dir = (
        Path(sys.argv[1])
        if len(sys.argv) > 1
        else Path("BackportLith/unp")
    )
    probes = {
        "7.01": shell_dir / "7.01/system/vsh/SceShellCore.elf",
        "10.01": shell_dir / "10.01/system/vsh/SceShellCore.elf",
        "11.00": shell_dir / "11.00/system/vsh/SceShellCore.elf",
    }
    for ver, path in probes.items():
        gate = next(g for v, _s, g in parse_fw() if v == ver)
        if not path.is_file():
            print(f"missing {ver} {path}")
            continue
        slots = verify_slots(path, gate)
        if not slots:
            print(f"{ver}: DDD table not found")
            continue
        d1, h1 = slots[0]
        d2, h2 = slots[1]
        ok = d1 == gate + DISMISS_REL[0] and d2 == gate + DISMISS_REL[1]
        print(
            f"{ver} gate1={gate:#x} dismiss +8={d1:#x} h={h1:#x} "
            f"+9={d2:#x} h={h2:#x} {'OK' if ok else 'MISMATCH'}"
        )

    print("\n# fw_table dismiss columns (gate1+8, gate1+9):")
    for ver, _sig, gate in parse_fw():
        d1, d2 = DISMISS_REL
        print(f'    {{ "{ver}",  0x{_sig:X}, 0x{gate:X}, 0x{gate + d1:X}, 0x{gate + d2:X} }},')


if __name__ == "__main__":
    main()