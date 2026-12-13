#!/usr/bin/env bash
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo ./uninstall.sh"; exit 1; }
echo "Available themes:"; plymouth-set-default-theme -l
T="${1:-}"
[ -n "$T" ] || read -rp "Theme to switch back to (e.g. bgrt, spinner): " T
plymouth-set-default-theme -R "$T"
rm -rf /usr/share/plymouth/themes/caelestia
echo "Removed."
