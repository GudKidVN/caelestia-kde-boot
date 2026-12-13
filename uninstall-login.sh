#!/usr/bin/env bash
set -euo pipefail
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, without sudo."; exit 1; }
systemctl --user disable caelestia-fade.service caelestia-fade-ready.service 2>/dev/null || true
rm -f ~/.config/systemd/user/caelestia-fade.service ~/.config/systemd/user/caelestia-fade-ready.service
rm -rf ~/.local/share/caelestia-boot ~/.local/share/plasma/look-and-feel/org.caelestia.blacksplash
kwriteconfig6 --file ksplashrc --group KSplash --key Theme Breeze
systemctl --user daemon-reload
echo "Removed (settings kept in ~/.config/caelestia-boot). Splash set back to Breeze."
