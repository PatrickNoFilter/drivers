#!/usr/bin/env bash
# Install printer/scanner drivers listed in drivers.toml and configure
# supported USB printers with their ESC/P-R PPD.
#   ./install.sh --list
#   ./install.sh cups epson-l1250
set -euo pipefail
cd "$(dirname "$0")"

python3 - "$@" <<'PY'
import os
import shutil
import subprocess
import sys
import time
import tomllib

SUDO = [] if os.geteuid() == 0 else ["sudo"]


def run(cmd, **kwargs):
    print("$ " + " ".join(cmd), flush=True)
    return subprocess.call(cmd, **kwargs)


def tool(name, fallback):
    found = shutil.which(name)
    if found:
        return found
    if os.path.exists(fallback):
        return fallback
    return None


def find_usb_uri(match):
    lpinfo = tool("lpinfo", "/usr/sbin/lpinfo")
    if not lpinfo:
        return None
    try:
        out = subprocess.check_output([lpinfo, "-v"], text=True,
                                      stderr=subprocess.DEVNULL)
    except Exception:
        return None
    for line in out.splitlines():
        line = line.strip()
        if not line.startswith("direct usb://"):
            continue
        uri = line.split(None, 1)[1]
        if match.lower() not in uri.lower():
            continue
        if "FAX" in uri.upper():
            continue
        return uri
    return None


def ensure_ippusb_blacklist(key, model):
    quirks_dir = "/etc/ipp-usb/quirks"
    if not model or not os.path.isdir(quirks_dir):
        return
    path = os.path.join(quirks_dir, f"ignore-{key}.conf")
    conf = f"[{model}]\n  blacklist = true\n"
    print(f"==> Letting usblp handle {model} (ignoring ipp-usb)", flush=True)
    subprocess.run(SUDO + ["tee", path], input=conf, text=True,
                   stdout=subprocess.DEVNULL, check=False)
    subprocess.run(SUDO + ["systemctl", "restart", "ipp-usb"], check=False)
    time.sleep(2)


def configure_usb_printer(key, item):
    ppd = item.get("ppd")
    if not ppd:
        return None
    lpadmin = tool("lpadmin", "/usr/sbin/lpadmin")
    if not lpadmin:
        print(f"{key}: CUPS not installed, skipping printer setup", flush=True)
        return None
    match = item.get("usb_match", "")
    uri = find_usb_uri(match)
    if not uri and item.get("ippusb_blacklist"):
        ensure_ippusb_blacklist(key, item["ippusb_blacklist"])
        uri = find_usb_uri(match)
    if not uri:
        print(f"{key}: no matching USB printer found "
              f"(looked for '{match}'), skipping queue setup", flush=True)
        return None
    queue = item.get("queue", key)
    model = f"escpr:0/cups/model/epson-inkjet-printer-escpr/{ppd}"
    print(f"==> Configuring {queue} on {uri}", flush=True)
    run(SUDO + [lpadmin, "-p", queue, "-E", "-v", uri, "-m", model,
         "-L", "USB", "-D", item.get("name", queue)])
    enable = tool("cupsenable", "/usr/sbin/cupsenable")
    accept = tool("cupsaccept", "/usr/sbin/cupsaccept")
    if enable:
        run(SUDO + [enable, queue])
    if accept:
        run(SUDO + [accept, queue])
    return queue


with open("drivers.toml", "rb") as fh:
    drivers = tomllib.load(fh)

args = sys.argv[1:]
if not args or args[0] in ("-h", "--help"):
    print(__doc__ or "usage: ./install.sh [--list] <driver>...")
    print("available:")
    for key, item in drivers.items():
        print(f"  {key:16} {item.get('name', '')}")
    sys.exit(0)

if args[0] == "--list":
    for key, item in drivers.items():
        print(f"{key:16} {item.get('name', '')}")
    sys.exit(0)

first_queue = None
for key in args:
    item = drivers.get(key)
    if not item:
        print(f"unknown driver: {key}")
        continue
    packages = item.get("packages") or []
    if packages:
        run(SUDO + ["apt-get", "install", "-y"] + packages)
    debs = item.get("debs") or []
    if debs:
        run(SUDO + ["apt-get", "install", "-y"] + [os.path.abspath(d) for d in debs])
    flatpak = item.get("flatpak")
    if flatpak:
        run(["flatpak", "install", "-y", "flathub", flatpak])
    script = item.get("script")
    if script:
        run(["bash", os.path.abspath(script)])
    queue = configure_usb_printer(key, item)
    if queue and first_queue is None:
        first_queue = queue

if first_queue:
    lpadmin = tool("lpadmin", "/usr/sbin/lpadmin")
    if lpadmin:
        run(SUDO + [lpadmin, "-d", first_queue])
PY
