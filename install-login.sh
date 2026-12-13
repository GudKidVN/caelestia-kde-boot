#!/usr/bin/env bash
# Run as your normal user (NOT with sudo). Installs: black KDE splash + login transition (waits for the shell, then zoom/fade reveal).
set -euo pipefail
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, without sudo."; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)/login"

QML="$(command -v qml6 || command -v qml-qt6 || true)"
[ -n "$QML" ] || for p in /usr/lib/qt6/bin/qml /usr/lib64/qt6/bin/qml; do [ -x "$p" ] && QML="$p" && break; done
[ -n "$QML" ] || { echo "Qt6 QML runner not found (package qt6-declarative on Arch/CachyOS)."; exit 1; }
echo "Using QML runner: $QML"

# 1) black splash theme
mkdir -p ~/.local/share/plasma/look-and-feel
rm -rf ~/.local/share/plasma/look-and-feel/org.caelestia.blacksplash
cp -r "$HERE/look-and-feel/org.caelestia.blacksplash" ~/.local/share/plasma/look-and-feel/
kwriteconfig6 --file ksplashrc --group KSplash --key Engine KSplashQML
kwriteconfig6 --file ksplashrc --group KSplash --key Theme org.caelestia.blacksplash

# 2) login transition: overlay + shell waiter (systemd user services)
mkdir -p ~/.local/share/caelestia-boot ~/.config/systemd/user ~/.config/caelestia-boot
cp "$HERE/fade.qml" "$HERE/wait-ready.sh" ~/.local/share/caelestia-boot/
chmod +x ~/.local/share/caelestia-boot/wait-ready.sh
[ -f ~/.config/caelestia-boot/fade.conf ] || cp "$HERE/fade.conf.default" ~/.config/caelestia-boot/fade.conf
sed "s#@QML@#$QML#" "$HERE/caelestia-fade.service.in" > ~/.config/systemd/user/caelestia-fade.service
cp "$HERE/caelestia-fade-ready.service" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable caelestia-fade.service caelestia-fade-ready.service

echo
echo "Done. Test the transition now (black, then zoom/fade reveal after ~3 s):"
echo "  rm -f \$XDG_RUNTIME_DIR/caelestia-ready; export QML_XHR_ALLOW_FILE_READ=1"
echo "  sed \"s#@READY@#\$XDG_RUNTIME_DIR/caelestia-ready#\" ~/.local/share/caelestia-boot/fade.qml > /tmp/fade-test.qml"
echo "  (sleep 3; echo 1 > \$XDG_RUNTIME_DIR/caelestia-ready) & $QML /tmp/fade-test.qml"
echo "Settings (what counts as 'shell ready', extra settle time): ~/.config/caelestia-boot/fade.conf"
echo "Look/length of the reveal: constants at the top of ~/.local/share/caelestia-boot/fade.qml"
