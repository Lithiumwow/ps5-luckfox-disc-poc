#!/usr/bin/env python3
import argparse
import ctypes
import ipaddress
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
EXPLOIT = os.path.join(HERE, "blu-point", "exploit.py")
BYPASS = os.path.join(HERE, "ps5-ddd-bypass", "ps5-ddd-bypass.elf")
DDD_AUTO_DISMISS_CANDIDATES = (
    "payloads/ddd-auto-dismiss.elf",
    "luckfox/payloads/ddd-auto-dismiss.elf",
)
LOADER_PORT = 9021
DISCOVERY_PORT = 9302
HOST_LL = "fe80::1"
FIRMWARES = (
    "7.00 7.01 7.20 7.40 7.60 7.61 8.00 8.20 8.40 8.60 9.00 9.20 9.40 9.60 10.00 10.01 10.20 10.40 10.60 "
    "11.00 11.20 11.40 11.60 12.00 12.02 12.20 12.40 12.60 12.70 13.00 13.20 13.60"
).split()
STAGES = (
    ("Solicit from", 25, "stage1"),
    ("GOT-leak REQUEST", 45, "leak"),
    ("GOT LEAK", 45, "leak"),
    ("ROP overwrite", 60, "rop"),
    ("KASLR", 70, "kaslr"),
    ("Privilege escalation complete", 85, "kernel"),
    ("RELAPSE: DONE", 90, "jailbroken"),
)
SETUP = """
One-time PS5 setup, with a controller at the console:
  Settings > Network > Settings > Set Up Internet Connection > your network >
  Advanced Settings:
    IP Address Settings : Manual
    IP Address          : a fixed address on your LAN (use it as --ps5-ip)
    Subnet Mask         : your LAN mask (e.g. 255.255.255.0)
    Default Gateway     : your router (e.g. 192.168.1.1)
    DNS                 : leave as you have them
    MTU                 : Automatic     Proxy : Do Not Use
  The connection test may report the internet as failed; that is fine. The
  manual IP is still saved, and the exploit needs it.
"""


class Failed(Exception):
    pass


class Cancelled(Exception):
    pass


class LinuxNetwork:
    KNOBS = ("accept_ra", "autoconf", "dad_transmits", "accept_dad", "disable_ipv6")

    def __init__(self):
        self.saved = {}
        self.added = False

    def ip(self, *args):
        done = subprocess.run(["ip", "-j", *args], capture_output=True, text=True)
        try:
            return json.loads(done.stdout or "[]")
        except ValueError:
            return []

    def default_iface(self):
        return next((r["dev"] for r in self.ip("route", "show", "default") if r.get("dev")), "")

    def address(self, iface):
        for link in self.ip("-4", "addr", "show", "dev", iface):
            for info in link.get("addr_info", []):
                if info.get("local"):
                    return info["local"], info["prefixlen"]
        return "", None

    def gateway(self, iface):
        return next((r["gateway"] for r in self.ip("route", "show", "default", "dev", iface) if r.get("gateway")), "")

    def mac(self, ip):
        subprocess.run(["ping", "-c1", "-W2", ip], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        found = next((n["lladdr"] for n in self.ip("neigh", "show", ip) if n.get("lladdr")), "")
        if found:
            return found
        # BusyBox / Luckfox Buildroot: `ip -j` is often unsupported — parse text.
        done = subprocess.run(["ip", "neigh", "show", ip], capture_output=True, text=True)
        matched = re.search(r"lladdr\s+([0-9a-f]{2}(?::[0-9a-f]{2}){5})", done.stdout or "", re.I)
        return matched.group(1).lower() if matched else ""

    def privileged(self):
        return os.geteuid() == 0

    def rights(self):
        if self.privileged():
            return "admin"
        return "ask" if shutil.which("pkexec") else "missing"

    def knob(self, iface, name):
        return "/proc/sys/net/ipv6/conf/%s/%s" % (iface, name)

    def write(self, iface, name, value):
        with open(self.knob(iface, name), "w") as f:
            f.write(value)

    def carrier_up(self, iface):
        try:
            with open("/sys/class/net/%s/carrier" % iface) as f:
                return f.read().strip() == "1"
        except OSError:
            return False

    def wait_carrier(self, iface, seconds=120):
        for left in range(seconds, 0, -1):
            if self.carrier_up(iface):
                return True
            if left % 15 == 0:
                print(
                    "Waiting for Ethernet link on %s (carrier down — PS5 on, cable to RJ45?)… %ds"
                    % (iface, left),
                    flush=True,
                )
            time.sleep(1)
        return self.carrier_up(iface)

    def _link_local_present(self, iface):
        done = subprocess.run(["ip", "-6", "addr", "show", "dev", iface], capture_output=True, text=True)
        return HOST_LL in (done.stdout or "")

    def add_host_link_local(self, iface):
        addr = HOST_LL + "/64"
        subprocess.run(["ip", "-6", "addr", "del", addr, "dev", iface], stderr=subprocess.DEVNULL)
        for cmd in (
            ["ip", "-6", "addr", "add", addr, "dev", iface, "scope", "link", "nodad"],
            ["ip", "-6", "addr", "add", addr, "dev", iface],
            ["ip", "-6", "addr", "add", addr, "dev", iface, "scope", "link"],
        ):
            if subprocess.run(cmd, capture_output=True).returncode == 0:
                return True
        if shutil.which("ifconfig"):
            if subprocess.run(["ifconfig", iface, "inet6", "add", addr], capture_output=True).returncode == 0:
                return True
        return self._link_local_present(iface)

    def ensure_ipv6(self):
        if os.path.isfile("/proc/net/if_inet6"):
            return
        ko = "/oem/usr/ko/ipv6.ko"
        if os.path.isfile(ko):
            subprocess.run(["insmod", ko], stderr=subprocess.DEVNULL)

    def prepare(self, iface):
        self.ensure_ipv6()
        subprocess.run(["ip", "link", "set", iface, "up"], stderr=subprocess.DEVNULL)
        if not self.wait_carrier(iface):
            raise Failed(
                "No Ethernet link on %s (carrier=0). Use a cable Luckfox RJ45 → PS5 LAN, PS5 powered on, "
                "manual IP 10.77.0.2 gateway 10.77.0.1." % iface
            )
        for name in self.KNOBS:
            path = self.knob(iface, name)
            if not os.path.isfile(path):
                continue
            with open(path) as f:
                self.saved[name] = f.read().strip()
        for name in self.saved:
            self.write(iface, name, "0")
        self.added = self.add_host_link_local(iface)
        if not self.added:
            raise Failed(
                "Could not add IPv6 link-local %s on %s (kernel said no). Reboot the Luckfox with the cable plugged."
                % (HOST_LL, iface)
            )

    def restore(self, iface):
        if self.added:
            subprocess.run(["ip", "-6", "addr", "del", HOST_LL + "/64", "dev", iface], stderr=subprocess.DEVNULL)
        for name, value in self.saved.items():
            try:
                self.write(iface, name, value)
            except OSError:
                continue


class WindowsNetwork:
    RULE = "PS5-Tools-Disc"

    def __init__(self):
        self.ruled = False
        self.enabled = False

    def shell(self, script):
        head = "$ErrorActionPreference='Stop'; [Console]::OutputEncoding=[Text.Encoding]::UTF8; "
        return subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", head + script], capture_output=True, encoding="utf-8", errors="replace")

    def ask(self, script):
        return self.shell("try { %s } catch { }" % script).stdout.strip()

    def quoted(self, text):
        return "'%s'" % text.replace("'", "''")

    def default_iface(self):
        return self.ask(
            "Get-NetRoute -DestinationPrefix '0.0.0.0/0' -AddressFamily IPv4 | Sort-Object { $_.RouteMetric + $_.InterfaceMetric }"
            " | Select-Object -First 1 -ExpandProperty InterfaceAlias"
        )

    def address(self, iface):
        found = self.ask(
            "Get-NetIPAddress -InterfaceAlias %s -AddressFamily IPv4 | Select-Object -First 1 | ForEach-Object { $_.IPAddress + '/' + $_.PrefixLength }"
            % self.quoted(iface)
        )
        ip, _, prefix = found.partition("/")
        return (ip, int(prefix)) if prefix else ("", None)

    def gateway(self, iface):
        return self.ask(
            "Get-NetRoute -DestinationPrefix '0.0.0.0/0' -InterfaceAlias %s -AddressFamily IPv4 | Select-Object -First 1 -ExpandProperty NextHop"
            % self.quoted(iface)
        )

    def mac(self, ip):
        subprocess.run(["ping", "-n", "1", "-w", "1000", ip], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        found = self.ask("Get-NetNeighbor -IPAddress %s | Select-Object -First 1 -ExpandProperty LinkLayerAddress" % self.quoted(ip))
        mac = found.replace("-", ":").lower()
        return mac if re.fullmatch("[0-9a-f]{2}(:[0-9a-f]{2}){5}", mac) and mac != "00:00:00:00:00:00" else ""

    def privileged(self):
        return bool(ctypes.windll.shell32.IsUserAnAdmin())

    def rights(self):
        return "admin" if self.privileged() else "ask"

    def prepare(self, iface):
        name = self.quoted(iface)
        if self.ask("(Get-NetAdapterBinding -Name %s -ComponentID ms_tcpip6).Enabled" % name) == "False":
            if self.shell("Enable-NetAdapterBinding -Name %s -ComponentID ms_tcpip6" % name).returncode != 0:
                raise Failed("Could not turn on IPv6 for %s." % iface)
            self.enabled = True
            time.sleep(3)
        self.shell("Remove-NetFirewallRule -Name '%s'" % self.RULE)
        done = self.shell(
            "New-NetFirewallRule -Name '%s' -DisplayName 'PS5-Tools disc drive fix' -Direction Inbound -Protocol UDP -LocalPort 547"
            " -RemoteAddress fe80::/10 -Action Allow -Profile Any | Out-Null" % self.RULE
        )
        self.ruled = done.returncode == 0
        if not self.ruled:
            raise Failed("Could not let the PS5's requests through the Windows firewall.")

    def restore(self, iface):
        if self.ruled:
            self.shell("Remove-NetFirewallRule -Name '%s'" % self.RULE)
        if self.enabled:
            self.shell("Disable-NetAdapterBinding -Name %s -ComponentID ms_tcpip6" % self.quoted(iface))


def link_local(mac):
    raw = bytearray(int(part, 16) for part in re.split("[:-]", mac))
    raw[0] ^= 2
    return str(ipaddress.IPv6Address(b"\xfe\x80" + bytes(6) + bytes(raw[:3]) + b"\xff\xfe" + bytes(raw[3:])))


def ipv4(text):
    try:
        return str(ipaddress.IPv4Address(text))
    except ValueError:
        raise argparse.ArgumentTypeError("not an IPv4 address: %s" % text)


def mac_address(text):
    if not re.fullmatch(r"[0-9a-fA-F]{1,2}([:-][0-9a-fA-F]{1,2}){5}", text):
        raise argparse.ArgumentTypeError("not a MAC address: %s" % text)
    return text


def detect_firmware(ip):
    request = b"SRCH * HTTP/1.1\ndevice-discovery-protocol-version:00030010\n"
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.settimeout(1)
        for _ in range(2):
            try:
                s.sendto(request, (ip, DISCOVERY_PORT))
                found = re.search(rb"system-version:(\d{2})(\d{2})\d{4}", s.recv(2048))
            except OSError:
                continue
            return "%d.%s" % (int(found[1]), found[2].decode()) if found else ""
    return ""


def netinfo(net, iface, ps5_ip, mac):
    host_ip, prefix = net.address(iface) if iface else ("", None)
    mask = str(ipaddress.IPv4Network((0, prefix)).netmask) if prefix is not None else ""
    gateway = net.gateway(iface) if iface else ""
    return {
        "iface": iface,
        "host_ip": host_ip,
        "subnet_mask": mask,
        "gateway": gateway,
        "ps5_ip": ps5_ip,
        "ps5_mac": mac,
        "ps5_ll": link_local(mac) if mac else "",
        "firmware": detect_firmware(ps5_ip),
        "rights": net.rights(),
        "firmwares": FIRMWARES,
        "recommended": {"ip": ps5_ip, "subnet_mask": mask, "gateway": gateway, "dns": "keep your current values"},
    }


class Fix:
    def __init__(self, args, net):
        self.args = args
        self.net = net
        self.finished = threading.Event()
        self.cancelled = False
        self.exploit = None

    def progress(self, percent, key):
        if self.args.no_prompt:
            print("@@PROGRESS %d discfix.progress.%s" % (percent, key), flush=True)

    def wanted(self):
        return not self.args.while_exists or os.path.exists(self.args.while_exists)

    def check(self):
        if self.cancelled or not self.wanted():
            raise Cancelled()

    def watch(self):
        while not self.finished.wait(0.3):
            if not self.wanted():
                self.cancelled = True
                if self.exploit:
                    self.exploit.terminate()
                    return

    def jailbreak(self, iface, mac, ps5_ll):
        a = self.args
        command = [
            sys.executable, "-X", "utf8", "-B", "-u", EXPLOIT, "--iface", iface, "--target-ip", a.ps5_ip, "--firmware", a.firmware,
            "--payload", "relapse", "--s2-wait", str(a.s2_wait), "--skip-stage1-reply", "--fire-on-request",
            "--ra-dest", ps5_ll, "--ra-dest-mac", mac,
        ]
        env = dict(
            os.environ,
            BLUPOINT_S2LOG=os.devnull,
            PYTHONIOENCODING="utf-8",
            BLUPOINT_STAGE1_REQUEST_TIMEOUT=os.environ.get("BLUPOINT_STAGE1_REQUEST_TIMEOUT", "15"),
        )
        self.check()
        self.exploit = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, encoding="utf-8", errors="replace")
        for line in self.exploit.stdout:
            print(line, end="", flush=True)
            if "Solicit from" in line:
                print("@@STATUS solicit_seen", flush=True)
            elif "RELAPSE: DONE" in line:
                print("@@STATUS jailbroken", flush=True)
            elif "no Solicit yet" in line:
                print("@@STATUS waiting_dhcpv6", flush=True)
            for text, percent, key in STAGES:
                if text in line:
                    self.progress(percent, key)
                    break
        code = self.exploit.wait()
        self.check()
        if code != 0:
            raise Failed(
                "The exploit did not complete (exit %d). Nothing was changed on the console. Power it off and on and\n"
                "try again. Check that it uses a MANUAL IP and that the firmware matches." % code
            )

    def connect(self):
        for _ in range(20):
            self.check()
            try:
                return socket.create_connection((self.args.ps5_ip, LOADER_PORT), 1)
            except OSError:
                time.sleep(0.5)
        raise Failed("The ELF loader did not come up on port %d." % LOADER_PORT)

    def send_elf_file(self, path, label=None):
        path = os.path.abspath(path)
        if not os.path.isfile(path):
            raise Failed("ELF not found: %s" % path)
        name = label or os.path.basename(path)
        data = open(path, "rb").read()
        print("Sending %s (%d bytes) -> %s:%d ..." % (name, len(data), self.args.ps5_ip, LOADER_PORT), flush=True)
        try:
            with self.connect() as loader:
                loader.settimeout(30)
                loader.sendall(data)
                reply = b""
                try:
                    while chunk := loader.recv(4096):
                        reply += chunk
                except (socket.timeout, ConnectionResetError):
                    pass
        except OSError as error:
            raise Failed("Could not send %s: %s" % (name, error))
        if reply:
            print(reply.decode("utf-8", "replace"), flush=True)

    def manifest_paths(self):
        m = getattr(self.args, "manifest", "") or ""
        if not m:
            return []
        path = m if os.path.isabs(m) else os.path.join(HERE, m)
        if not os.path.isfile(path):
            raise Failed("Manifest not found: %s" % path)
        out = []
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                line = line.split("#", 1)[0].strip()
                if not line:
                    continue
                p = line if os.path.isabs(line) else os.path.join(HERE, line)
                if not os.path.isfile(p):
                    raise Failed("Manifest missing file: %s" % p)
                out.append(os.path.abspath(p))
        return out

    def ddd_auto_dismiss_elf(self):
        for rel in DDD_AUTO_DISMISS_CANDIDATES:
            p = os.path.join(HERE, rel)
            if os.path.isfile(p):
                return os.path.abspath(p)
        return ""

    def deliver(self):
        self.connect().close()
        self.progress(95, "sending")
        manifest = self.manifest_paths()
        ddd = BYPASS
        skip = set()
        if manifest:
            for p in manifest:
                if os.path.basename(p) == "ps5-ddd-bypass.elf":
                    ddd = p
                    skip.add(p)
                    break
        print("Sending the disc-drive bypass payload...", flush=True)
        self.send_elf_file(ddd, "ps5-ddd-bypass.elf")
        dismiss = self.ddd_auto_dismiss_elf()
        if dismiss:
            skip.add(dismiss)
            print("Sending pairing-dialog auto-dismiss payload...", flush=True)
            time.sleep(1.5)
            self.send_elf_file(dismiss, "ddd-auto-dismiss.elf")
            print("@@STATUS ddd_auto_dismiss_sent", flush=True)
        else:
            print(
                "@@STATUS ddd_sent_manual_ok — dismiss Register disc drive on PS5 (Cross). "
                "See DDD-AUTO-DISMISS.md for auto-close status.",
                flush=True,
            )
        for p in manifest:
            if p in skip:
                continue
            time.sleep(0.5)
            self.send_elf_file(p)
        if manifest:
            print("Payload manager list (%d extra) done." % (len(manifest) - len(skip)), flush=True)

    def run(self, iface, mac):
        ps5_ll = link_local(mac)
        print("Interface : %s\nPS5       : %s  (%s)\nPS5 IPv6  : %s\nFirmware  : %s\n" % (iface, self.args.ps5_ip, mac, ps5_ll, self.args.firmware), flush=True)
        threading.Thread(target=self.watch, daemon=True).start()
        try:
            self.net.prepare(iface)
            self.progress(5, "ready")
            if not self.args.no_prompt:
                print("Make sure the PS5 network is set to a MANUAL IP (see --help). This is required.\n")
                input("Power the PS5 OFF completely. When it is fully off, press Enter here. ")
                print("\n>>> POWER ON the PS5 now. <<<\n", flush=True)
            self.progress(10, "waiting_boot")
            if self.args.no_prompt:
                print(
                    "Listener is live.\n"
                    "Trigger (pick one): full PS5 power-off then power on with this running; "
                    "or Settings → Network → disconnect wired / connect again.\n"
                    "Do not rely on 'Test Internet' alone if the console already has a lease — "
                    "that often sends Renew/Rebind, not Solicit.\n",
                    flush=True,
                )
                print("@@STATUS waiting_dhcpv6", flush=True)
            self.jailbreak(iface, mac, ps5_ll)
            self.deliver()
        finally:
            self.finished.set()
            if self.exploit and self.exploit.poll() is None:
                self.exploit.kill()
                self.exploit.wait()
            self.net.restore(iface)
        self.progress(100, "done")
        print("@@STATUS chain_complete", flush=True)
        print("Bypass sent. On the PS5, dismiss the disc message with the controller. The disc then mounts.")
        print("A full power-off clears the bypass; run this again when you need it.", flush=True)


def parser():
    p = argparse.ArgumentParser(
        prog="fix-disc-drive", description="Get a PS5 disc drive that lost its pairing working again, offline.", epilog=SETUP,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    p.add_argument("--ps5-ip", required=True, type=ipv4, help="the PS5's IPv4 address (the manual IP set below)")
    p.add_argument("--iface", default="", help="network interface on the PS5's network (default: the one with the default route)")
    p.add_argument("--mac", type=mac_address, help="the PS5's MAC address (default: detected while the PS5 is on)")
    p.add_argument("--firmware", default="13.20", help="PS5 firmware (default: 13.20). Supported: " + ", ".join(FIRMWARES))
    p.add_argument("--s2-wait", type=int, default=120, help="stage-2 listen window in seconds (default: 120)")
    p.add_argument("--netinfo", action="store_true", help="print the network values for the PS5 as JSON and exit")
    p.add_argument("--no-prompt", action="store_true", help="never ask, print progress lines for an app")
    p.add_argument("--log", default="", metavar="FILE", help="write the output to this file")
    p.add_argument("--while-exists", default="", metavar="FILE", help="stop when this file is removed")
    p.add_argument(
        "--manifest",
        default="",
        metavar="FILE",
        help="after Relapse: extra ELFs for elfldr :9021 (one path per line); include ps5-ddd-bypass.elf first or omit to use bundled DDD only",
    )
    p.add_argument(
        "--always-on",
        action="store_true",
        help="after success or failure, listen again (Luckfox / router daemon mode)",
    )
    p.add_argument(
        "--always-on-retry",
        type=int,
        default=30,
        help="seconds to wait before retry when --always-on and a run failed (default: 30)",
    )
    p.add_argument(
        "--always-on-cooldown",
        type=int,
        default=15,
        help="seconds to wait after a successful run before listening again (default: 15)",
    )
    return p


def main():
    args = parser().parse_args()
    net = WindowsNetwork() if sys.platform == "win32" else LinuxNetwork()
    if args.log:
        sys.stdout = sys.stderr = open(args.log, "w", encoding="utf-8", buffering=1)
    iface = args.iface or net.default_iface()
    if args.netinfo:
        print(json.dumps(netinfo(net, iface, args.ps5_ip, args.mac or net.mac(args.ps5_ip)), separators=(",", ":")))
        return 0
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    if args.firmware not in FIRMWARES:
        print("Firmware %s is not supported. Supported: %s" % (args.firmware, ", ".join(FIRMWARES)), file=sys.stderr)
        return 1
    if not net.privileged():
        print("Raw network access needs administrator rights. Run this as root or administrator.", file=sys.stderr)
        return 1
    if not iface:
        print("No network interface found; pass --iface.", file=sys.stderr)
        return 1

    while True:
        fix = Fix(args, net)
        try:
            mac = args.mac or net.mac(args.ps5_ip)
            if not mac:
                if args.always_on:
                    print("Waiting for PS5 at %s (no MAC yet)..." % args.ps5_ip, flush=True)
                    time.sleep(5)
                    continue
                raise Failed("Could not detect the PS5's MAC address. Turn the PS5 on, or pass --mac.")
            fix.run(iface, mac)
        except Cancelled:
            print("Stopped.", flush=True)
            return 130
        except KeyboardInterrupt:
            return 130
        except Failed as error:
            fix.progress(0, "failed")
            print(error, file=sys.stderr, flush=True)
            if not args.always_on:
                return 1
            print("Always-on: retry in %ds..." % args.always_on_retry, flush=True)
            time.sleep(args.always_on_retry)
            continue
        if not args.always_on:
            return 0
        print(
            "Always-on: chain complete — listening again in %ds (reboot PS5 or Test Internet Connection)."
            % args.always_on_cooldown,
            flush=True,
        )
        time.sleep(args.always_on_cooldown)


if __name__ == "__main__":
    sys.exit(main())
