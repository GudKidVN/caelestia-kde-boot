#!/usr/bin/env bash
# Preview the installed theme for ~10 seconds. Best run from a TTY (Ctrl+Alt+F3), not inside the desktop session.
set -e
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo ./preview.sh"; exit 1; }
plymouthd --debug --debug-file=/tmp/plymouth-debug.log
plymouth --show-splash
sleep 10
plymouth quit
