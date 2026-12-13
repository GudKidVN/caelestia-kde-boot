#!/usr/bin/env bash
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo ./uninstall-sound.sh"; exit 1; }
systemctl disable caelestia-bootsound.service 2>/dev/null || true
rm -f /etc/systemd/system/caelestia-bootsound.service
rm -rf /usr/share/caelestia-boot
systemctl daemon-reload
THEME=/usr/share/plymouth/themes/caelestia
if [ -f "$THEME/caelestia.script" ]; then
    sed -i 's/^WAIT_FOR_SOUND = [01];/WAIT_FOR_SOUND = 0;/' "$THEME/caelestia.script"
    plymouth-set-default-theme -R caelestia
fi
echo "Removed. The animation now starts immediately again."
