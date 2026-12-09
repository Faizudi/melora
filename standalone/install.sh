#!/usr/bin/env bash
set -euo pipefail

REPO_STANDALONE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"

if [ "${1:-}" = "--uninstall" ]; then
  rm -f "${BIN_DIR}/melora-standalone" "${APP_DIR}/dev.faizudi.melora.desktop"
  echo "Uninstalled Melora Standalone from ${BIN_DIR} and ${APP_DIR}."
  exit 0
fi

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
sed "s|^Exec=.*|Exec=${BIN_DIR}/melora-standalone --toggle|" \
  "${REPO_STANDALONE}/melora.desktop" > "${APP_DIR}/dev.faizudi.melora.desktop"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" || true

echo "Installed:"
echo "  Binary : ${BIN_DIR}/melora-standalone"
echo "  Desktop: ${APP_DIR}/dev.faizudi.melora.desktop"
echo ""
if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
  echo "NOTE: ${BIN_DIR} is not in your current \$PATH."
  echo "Add 'export PATH=\"\$HOME/.local/bin:\$PATH\"' to your shell profile,"
  echo "or use '\$HOME/.local/bin/melora-standalone --toggle' in hyprland.conf."
  echo ""
fi
echo "Next: add the rules from:"
echo "  ${REPO_STANDALONE}/hyprland.conf.example"
echo "to your ~/.config/hypr/hyprland.conf"
