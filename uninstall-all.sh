#!/usr/bin/env bash
# Removes everything installed by install-all.sh (sound, login transition, Plymouth theme).
# Run as your normal user. Usage: ./uninstall-all.sh [fallback-plymouth-theme]
# It does NOT undo the edits to GRUB / mkinitcpio.conf; restore the *.bak-caelestia-* backups yourself if you want that.
set -uo pipefail
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, without sudo."; exit 1; }
ROOT="$(cd "$(dirname "$0")" && pwd)"

THEME="${1:-}"
if [ -z "$THEME" ]; then
    avail="$(plymouth-set-default-theme -l 2>/dev/null || true)"
    for t in bgrt spinner; do echo "$avail" | grep -qx "$t" && THEME="$t" && break; done
    [ -n "$THEME" ] || THEME="$(echo "$avail" | grep -vx caelestia | head -1)"
fi
[ -n "$THEME" ] || { echo "No other Plymouth theme found to switch back to. Pass one as an argument."; exit 1; }

sudo "$ROOT/uninstall-sound.sh" || true
"$ROOT/uninstall-login.sh" || true
sudo "$ROOT/uninstall.sh" "$THEME"
echo "All removed. Plymouth theme is now: $THEME"
