#!/usr/bin/env python3
"""Patch dismiss_bss/dismiss_bss2 = gate1+slot1, gate1+slot2 in src/main.c."""
from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen_dismiss_from_shellcore import parse_fw  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
MAIN = ROOT / "src" / "main.c"


def main() -> None:
    s1 = int(sys.argv[1]) if len(sys.argv) > 1 else 2
    s2 = int(sys.argv[2]) if len(sys.argv) > 2 else 3
    note = f"gate1+{s1}/+{s2} modal dismiss candidates; +8/+9 failed 9.60 HW"
    text = MAIN.read_text(encoding="utf-8")
    text = re.sub(
        r"/\* dismiss_bss/dismiss_bss2 = [^*]+ \*/",
        f"/* dismiss_bss/dismiss_bss2 = {note} */",
        text,
        count=1,
    )
    row_re = re.compile(
        r'^(\s*\{ "([^"]+)",\s+0x[0-9A-Fa-f]+,\s+0x([0-9A-Fa-f]+)),\s+0x[0-9A-Fa-f]+,\s+0x[0-9A-Fa-f]+ \},'
    )
    gates = {ver: gate for ver, _sig, gate in parse_fw()}
    out_lines: list[str] = []
    for line in text.splitlines():
        m = row_re.match(line)
        if m and m.group(2) in gates:
            gate = gates[m.group(2)]
            d1, d2 = gate + s1, gate + s2
            line = f"{m.group(1)}, 0x{d1:X}, 0x{d2:X} }},"
        out_lines.append(line)
    MAIN.write_text("\n".join(out_lines) + "\n", encoding="utf-8")
    print(f"applied dismiss +{s1}/+{s2} to", MAIN)


if __name__ == "__main__":
    main()