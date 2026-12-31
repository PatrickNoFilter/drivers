#!/usr/bin/env bash
# Install ESC/P Utility (Epson maintenance GUI) from source.
#   ./install-escp-utility.sh
#
# Provides Nozzle Check, Head Cleaning, printer status and approximate ink
# levels for Epson ESC/P-R printers over USB (L1250/L6190).
set -euo pipefail

REPO_URL="https://github.com/akhmadqasim/escp-utility.git"
SRC_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/escp-utility/src"
BIN_ROOT="$HOME/.local"

command -v git >/dev/null 2>&1 || { echo "git is required" >&2; exit 1; }

# slint 1.18 needs rustc >= 1.92; Debian trixie ships 1.85, so use rustup.
need_rustup=0
if [[ ! -x "$HOME/.cargo/bin/rustc" ]]; then
  need_rustup=1
else
  ver="$("$HOME/.cargo/bin/rustc" --version | awk '{print $2}')"
  if [[ "$(printf '%s\n%s\n' "1.92" "$ver" | sort -V | head -n1)" != "1.92" ]]; then
    need_rustup=1
  fi
fi
if [[ $need_rustup -eq 1 ]]; then
  echo "==> Installing Rust stable via rustup"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --profile minimal --default-toolchain stable
fi
export PATH="$HOME/.cargo/bin:$PATH"

echo "==> Fetching escp-utility"
mkdir -p "$(dirname "$SRC_DIR")"
if [[ -d "$SRC_DIR/.git" ]]; then
  git -C "$SRC_DIR" fetch --depth 1 origin
  git -C "$SRC_DIR" reset --hard FETCH_HEAD
else
  git clone --depth 1 "$REPO_URL" "$SRC_DIR"
fi

echo "==> Building and installing escp-utility"
cargo install --locked --path "$SRC_DIR" --root "$BIN_ROOT"

echo "==> Installing desktop entry and icon"
install -Dm644 "$SRC_DIR/packaging/escp-utility.desktop" \
  "$HOME/.local/share/applications/escp-utility.desktop"
install -Dm644 "$SRC_DIR/ui/icons/app.svg" \
  "$HOME/.local/share/icons/hicolor/scalable/apps/escp-utility.svg"
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
fi

echo "==> Installing udev rule for USB status/ink access"
if [[ ${EUID} -eq 0 ]]; then
  install -m 644 "$SRC_DIR/packaging/70-escp-utility.rules" \
    /etc/udev/rules.d/70-escp-utility.rules
  udevadm control --reload
  udevadm trigger --subsystem-match=usbmisc
else
  sudo install -m 644 "$SRC_DIR/packaging/70-escp-utility.rules" \
    /etc/udev/rules.d/70-escp-utility.rules
  sudo udevadm control --reload
  sudo udevadm trigger --subsystem-match=usbmisc
fi

echo "Installed ESC/P Utility -> $BIN_ROOT/bin/escp-utility"
echo "Run: escp-utility --utility --queue Epson_L1250"
