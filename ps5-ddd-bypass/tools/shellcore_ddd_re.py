#!/usr/bin/env python3
"""Static helpers for DDD gate/dismiss RE on SceShellCore.elf (mapbase RVAs)."""
from __future__ import annotations

import re
import struct
import sys
from dataclasses import dataclass
from pathlib import Path

from capstone import Cs, CS_ARCH_X86, CS_MODE_64


@dataclass
class ElfMap:
    path: Path
    loads: list[tuple[int, int, int]]  # (file_off, vaddr, filesz)

    @classmethod
    def open(cls, path: Path) -> "ElfMap":
        data = path.read_bytes()
        if data[:4] != b"\x7fELF":
            raise ValueError("not ELF")
        e_phoff = struct.unpack_from("<Q", data, 32)[0]
        e_phentsize = struct.unpack_from("<H", data, 54)[0]
        e_phnum = struct.unpack_from("<H", data, 56)[0]
        loads: list[tuple[int, int, int]] = []
        for i in range(e_phnum):
            off = e_phoff + i * e_phentsize
            p_type, p_flags, p_offset, p_vaddr, p_paddr, p_filesz, p_memsz, p_align = struct.unpack_from(
                "<IIQQQQQQ", data, off
            )
            if p_type == 1:
                loads.append((p_offset, p_vaddr, p_filesz))
        return cls(path=path, loads=loads)

    def va_to_file(self, va: int) -> int | None:
        for foff, vaddr, filesz in self.loads:
            if vaddr <= va < vaddr + filesz:
                return va - vaddr + foff
        return None

    def file_to_va(self, foff: int) -> int | None:
        for base_foff, vaddr, filesz in self.loads:
            if base_foff <= foff < base_foff + filesz:
                return foff - base_foff + vaddr
        return None

    def read_va(self, data: bytes, va: int, n: int) -> bytes:
        fo = self.va_to_file(va)
        if fo is None:
            return b""
        return data[fo : fo + n]

    def find_string_va(self, data: bytes, needle: bytes) -> int | None:
        foff = data.find(needle)
        while foff != -1:
            va = self.file_to_va(foff)
            if va is not None:
                return va
            foff = data.find(needle, foff + 1)
        return None

    def rip_ref_targets(self, data: bytes) -> dict[int, list[int]]:
        """Map RIP-relative lea/mov targets in executable first LOAD to referrers."""
        text_foff, text_va, text_sz = self.loads[0]
        text = data[text_foff : text_foff + text_sz]
        refs: dict[int, list[int]] = {}
        # lea reg, [rip+disp32]: 48/4c 8d modrm with mod=00 rm=101
        for i in range(len(text) - 7):
            b0, b1, b2 = text[i], text[i + 1], text[i + 2]
            if b1 != 0x8D or (b0 & 0xC7) not in (0x48, 0x4C):
                continue
            if (b2 & 0xC7) != 0x05:
                continue
            disp = struct.unpack_from("<i", text, i + 3)[0]
            insn_va = text_va + i
            next_va = insn_va + 7
            target = next_va + disp
            refs.setdefault(target, []).append(insn_va)
        return refs


def scan_gate_xrefs(elf: Path, gate1: int, gate2: int, emu: int) -> None:
    data = elf.read_bytes()
    m = ElfMap.open(elf)
    refs = m.rip_ref_targets(data)
    for name, va in [("gate1", gate1), ("emu", emu), ("gate2", gate2)]:
        xs = refs.get(va, [])
        print(f"  {name} {va:#x}: {len(xs)} lea rip refs", [hex(x) for x in xs[:6]])


def disasm_window(data: bytes, m: ElfMap, va: int, size: int = 0x200) -> None:
    fo = m.va_to_file(va)
    if fo is None:
        return
    chunk = data[fo : fo + size]
    md = Cs(CS_ARCH_X86, CS_MODE_64)
    md.detail = True
    for i in md.disasm(chunk, va):
        print(f"{i.address:#x}:\t{i.mnemonic}\t{i.op_str}")


def main() -> None:
    if len(sys.argv) < 3:
        print("usage: shellcore_ddd_re.py <SceShellCore.elf> <gate1_hex>")
        sys.exit(1)
    elf = Path(sys.argv[1])
    gate1 = int(sys.argv[2], 16)
    emu, gate2 = gate1 + 1, gate1 + 7
    print(elf.name, "gate1", hex(gate1))
    scan_gate_xrefs(elf, gate1, gate2, emu)
    data = elf.read_bytes()
    m = ElfMap.open(elf)
    for s in [b"shutdownDdd", b"dddPairingEmu", b"DddPairing", b"[DDD] The DDD sh"]:
        va = m.find_string_va(data, s)
        print(f"  str {s!r} @ {va:#x}" if va else f"  str {s!r} missing")


if __name__ == "__main__":
    main()