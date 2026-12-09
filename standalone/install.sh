#!/usr/bin/env bash
set -euo pipefail

REPO_STANDALONE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"

echo "==> Checking dependencies for Arch Linux + Hyprland..."
missing=()
for cmd in python3 playerctl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    missing+=("$cmd")
  fi
done

if ! python3 -c "import gi; gi.require_version('Gtk', '4.0'); gi.require_version('Adw', '1')" 2>/dev/null; then
  missing+=("python-gobject / gtk4 / libadwaita")
fi

if [ ${#missing[@]} -gt 0 ]; then
  echo "Missing dependencies: ${missing[*]}"
  echo "On Arch Linux, install with:"
  echo "  sudo pacman -S python python-gobject gtk4 libadwaita playerctl"
  exit 1
fi

mkdir -p "$BIN_DIR" "$APP_DIR"
chmod +x "${REPO_STANDALONE}/melora-standalone"
ln -sf "${REPO_STANDALONE}/melora-standalone" "${BIN_DIR}/melora-standalone"
cp "${REPO_STANDALONE}/melora.desktop" "${APP_DIR}/dev.faizudi.melora.desktop"

echo "Installed:"
echo "  Binary : ${BIN_DIR}/melora-standalone"
echo "  Desktop: ${APP_DIR}/dev.faizudi.melora.desktop"
echo ""
echo "Make sure ~/.local/bin is in your PATH, then add the rules from:"
echo "  ${REPO_STANDALONE}/hyprland.conf.example"
echo "to your ~/.config/hypr/hyprland.conf"
