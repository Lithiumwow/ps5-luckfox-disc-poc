#!/usr/bin/env python3
"""Set all fw_table dismiss_bss/dismiss_bss2 to 0 in src/main.c."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
main = ROOT / "src" / "main.c"
text = main.read_text(encoding="utf-8")
text = re.sub(
    r"/\* dismiss_bss.*? \*/",
    "/* dismiss_bss / dismiss_bss2: 0 (gate1+8/+9 failed 9.60 UI test; see FORK.md) */",
    text,
    count=1,
    flags=re.DOTALL,
)
text = re.sub(
    r'(\{ "[^"]+",\s+0x[0-9A-F]+,\s+0x[0-9A-F]+),\s+0x[0-9A-F]+,\s+0x[0-9A-F]+ \}',
    r"\1, 0, 0 }",
    text,
)
main.write_text(text, encoding="utf-8")
print("reverted dismiss columns in", main)