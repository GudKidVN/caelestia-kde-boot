#!/usr/bin/env bash
# Install the Caelestia Plymouth theme. Run with sudo.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo ./install.sh"; exit 1; }
command -v plymouth-set-default-theme >/dev/null || { echo "Plymouth is not installed (install the 'plymouth' package first)."; exit 1; }

SRC="$(cd "$(dirname "$0")" && pwd)/caelestia"
DEST=/usr/share/plymouth/themes/caelestia

rm -rf "$DEST"
mkdir -p "$DEST"
cp "$SRC"/* "$DEST"/
echo "Theme copied to $DEST"
if grep -qs 'caelestia-go' /etc/systemd/system/caelestia-bootsound.service; then
    sed -i 's/^WAIT_FOR_SOUND = [01];/WAIT_FOR_SOUND = 1;/' "$DEST/caelestia.script"
    echo "Synced boot sound service found: animation will wait for its signal."
fi

plymouth-set-default-theme -R caelestia
echo "Done. Make sure your kernel cmdline contains: quiet splash"
