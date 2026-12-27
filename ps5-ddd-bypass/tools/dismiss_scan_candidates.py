#!/usr/bin/env python3
"""List DDD gate table slots and UI-related strings for dismiss RE."""
from __future__ import annotations

import struct
import sys
from pathlib import Path


def find_table(data: bytes, gate1: int) -> int | None:
    for i in range(0, len(data) - 8, 8):
        if struct.unpack_from("<Q", data, i)[0] != gate1:
            continue
        if struct.unpack_from("<Q", data, i + 48)[0] == gate1 + 1:
            return i
    return None


def main() -> None:
    if len(sys.argv) < 3:
        print("usage: dismiss_scan_candidates.py <SceShellCore.elf> <gate1_hex>")
        sys.exit(1)
    elf = Path(sys.argv[1])
    gate1 = int(sys.argv[2], 16)
    data = elf.read_bytes()
    base = find_table(data, gate1)
    if base is None:
        print("DDD descriptor table not found")
        sys.exit(1)
    print(f"{elf.name} gate1={gate1:#x} table file offset {base:#x}\n")
    print("slot  rel   bss_rva      handler_rva")
    for slot in range(14):
        d = slot * 6
        bss = struct.unpack_from("<Q", data, base + d * 8)[0]
        handler = struct.unpack_from("<Q", data, base + (d + 3) * 8)[0]
        mark = ""
        if slot in (0, 1, 7, 8, 9):
            mark = "  <-- gl0ttis/dismiss test"
        elif slot in (2, 3, 10, 11):
            mark = "  <-- next candidate"
        print(f"{slot:4} +{slot:<2}  {bss:#10x}  {handler:#10x}{mark}")
    print("\n# UI strings (file offset):")
    for needle in [
        b"checkDddPairingStatus",
        b"workerForOpenDial",
        b"modal_msg",
        b"OpenDialog",
        b"unpaired.",
        b"shutdownDdd",
    ]:
        fo = data.find(needle)
        if fo >= 0:
            print(f"  {needle.decode():28} @ {fo:#x}")


if __name__ == "__main__":
    main()