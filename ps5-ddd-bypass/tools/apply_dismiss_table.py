#!/usr/bin/env python3
"""Patch src/main.c fw_table dismiss columns from gen_dismiss_from_shellcore rules."""
from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen_dismiss_from_shellcore import DISMISS_REL, parse_fw  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
MAIN = ROOT / "src" / "main.c"
FW = {ver: (sig, gate) for ver, sig, gate in parse_fw()}


def main() -> None:
    lines = MAIN.read_text(encoding="utf-8").splitlines()
    out: list[str] = []
    in_table = False
    for line in lines:
        if "static const struct fw_entry fw_table[]" in line:
            in_table = True
            out.append(line)
            continue
        if in_table and line.strip() == "};":
            in_table = False
            out.append(line)
            continue
        if in_table and line.strip().startswith('/* dismiss_bss'):
            out.append(
                "    /* dismiss_bss/dismiss_bss2 = gate1+8/+9 (retry); see tools/dismiss_RE_NOTES.md */"
            )
            continue
        if in_table:
            m = re.match(
                r'(\s*\{ "([^"]+)",\s+)(0x[0-9A-F]+,\s+)(0x[0-9A-F]+)(,.*)(\},?)',
                line,
            )
            if m and m.group(2) in FW:
                ver = m.group(2)
                sig, gate = FW[ver]
                d8, d9 = gate + DISMISS_REL[0], gate + DISMISS_REL[1]
                out.append(
                    f'{m.group(1)}0x{sig:X}, 0x{gate:X}, 0x{d8:X}, 0x{d9:X} }},'
                )
                continue
        out.append(line)
    MAIN.write_text("\n".join(out) + "\n", encoding="utf-8")
    print("applied gate+8/+9 dismiss to", MAIN)


if __name__ == "__main__":
    main()