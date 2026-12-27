"""PS5 firmware discovery for Blu-Point / Relapse (same UDP path as PS5-Tools netinfo).

Uses Sony device-discovery on UDP 9302 (SRCH → system-version). Parsed version
must exist in bundled ``offsets.py`` (libSceNet + kernel) before exploit runs —
same tables ``exploit.py`` / ``rop.py`` use via ``--firmware``.
"""
from __future__ import annotations

import re
import socket
import time

DISCOVERY_PORT = 9302
DISCOVERY_REQUEST = b"SRCH * HTTP/1.1\ndevice-discovery-protocol-version:00030010\n"
_SYSTEM_VERSION = re.compile(rb"system-version:\s*(\d{2})(\d{2})\d{4}", re.IGNORECASE)


def parse_system_version(data: bytes) -> str:
    """Return Blu-Point style version e.g. 9.60 from discovery payload."""
    m = _SYSTEM_VERSION.search(data)
    if not m:
        return ""
    return "%d.%s" % (int(m.group(1)), m.group(2).decode("ascii", errors="ignore"))


def normalize_firmware(version: str) -> str:
    version = (version or "").strip()
    if not version or version.lower() == "auto":
        return ""
    parts = version.split(".", 1)
    if len(parts) != 2 or not parts[1].isdigit():
        return version
    return "%d.%02d" % (int(parts[0]), int(parts[1]))


def _relapse_firmware_set():
    from chains.relapse_offsets import RELAPSE_OFFSETS
    from offsets import SCENET, KERNEL

    return set(SCENET.keys()) & set(KERNEL.keys()) & set(RELAPSE_OFFSETS.keys())


def relapse_firmware_list():
    return sorted(_relapse_firmware_set(), key=lambda v: [int(x) for x in v.split(".")])


def validate_relapse_firmware(version: str) -> str:
    """Ensure version exists in SCENET + KERNEL (what exploit.py loads)."""
    ver = normalize_firmware(version)
    supported = _relapse_firmware_set()
    if ver in supported:
        return ver
    available = ", ".join(relapse_firmware_list())
    raise ValueError("Firmware %s has no Relapse offsets in this blu-point tree. Supported: %s" % (ver, available))


def detect_firmware(ps5_ip: str, attempts: int = 12, timeout: float = 2.0) -> str:
    """Query PS5 discovery; return normalized version or \"\"."""
    for _ in range(attempts):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
            sock.settimeout(timeout)
            try:
                sock.sendto(DISCOVERY_REQUEST, (ps5_ip, DISCOVERY_PORT))
                data = sock.recv(8192)
            except OSError:
                time.sleep(0.35)
                continue
            ver = parse_system_version(data)
            if ver:
                try:
                    return validate_relapse_firmware(ver)
                except ValueError:
                    return ""
        time.sleep(0.35)
    return ""