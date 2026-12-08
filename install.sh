#!/usr/bin/env bash
# Install printer/scanner drivers listed in drivers.toml.
#   ./install.sh --list
#   ./install.sh cups epson-l1250
set -euo pipefail
cd "$(dirname "$0")"

python3 - "$@" <<'PY'
import os
import subprocess
import sys
import tomllib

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

for key in args:
    item = drivers.get(key)
    if not item:
        print(f"unknown driver: {key}")
        continue
    packages = item.get("packages") or []
    if packages:
        cmd = ["sudo", "apt-get", "install", "-y"] + packages
        print("$ " + " ".join(cmd), flush=True)
        subprocess.call(cmd)
    debs = item.get("debs") or []
    if debs:
        cmd = ["sudo", "apt-get", "install", "-y"] + [os.path.abspath(d) for d in debs]
        print("$ " + " ".join(cmd), flush=True)
        subprocess.call(cmd)
    flatpak = item.get("flatpak")
    if flatpak:
        cmd = ["flatpak", "install", "-y", "flathub", flatpak]
        print("$ " + " ".join(cmd), flush=True)
        subprocess.call(cmd)
PY
