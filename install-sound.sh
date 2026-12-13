#!/usr/bin/env bash
# Optional boot sound, synced with the Plymouth animation.
# Usage: sudo ./install-sound.sh [alsa-device]     e.g. plughw:CARD=PCH,DEV=0 (auto-detected if omitted)
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo ./install-sound.sh"; exit 1; }
command -v aplay >/dev/null || { echo "aplay not found. Install alsa-utils first."; exit 1; }
command -v plymouth-set-default-theme >/dev/null || { echo "Plymouth is not installed."; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
THEME=/usr/share/plymouth/themes/caelestia
[ -f "$THEME/caelestia.script" ] || { echo "Install the theme first: sudo ./install.sh"; exit 1; }

DEV="${1:-}"
if [ -z "$DEV" ]; then
    CARD="$(aplay -l | sed -n 's/^card [0-9]*: \([^ ]*\) \[.*/\1/p' | head -1)"
    [ -n "$CARD" ] || { echo "No sound card found (aplay -l). Pass a device as argument."; exit 1; }
    DEV="plughw:CARD=$CARD,DEV=0"
fi
echo "Sound device: $DEV"

install -Dm644 "$HERE/sound/boot-full.wav" /usr/share/caelestia-boot/boot-full.wav
sed "s#@DEV@#$DEV#" "$HERE/sound/caelestia-bootsound.service.in" > /etc/systemd/system/caelestia-bootsound.service
sed -i 's/^WAIT_FOR_SOUND = [01];/WAIT_FOR_SOUND = 1;/' "$THEME/caelestia.script"
systemctl daemon-reload
systemctl enable caelestia-bootsound.service
plymouth-set-default-theme -R caelestia
echo "Done. Reboot to try it: black screen first, then animation + sound start together."
