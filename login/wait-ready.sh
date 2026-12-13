#!/usr/bin/env bash
# Writes the sentinel file ($1) when the Caelestia shell looks ready. Settings: ~/.config/caelestia-boot/fade.conf
OUT="${1:?usage: wait-ready.sh <sentinel-file>}"
READY_CMD='pgrep -x quickshell >/dev/null || pgrep -x qs >/dev/null'
SETTLE_MS=1500
MAX_WAIT_S=25
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/caelestia-boot/fade.conf"
[ -f "$CONF" ] && . "$CONF"
start=$(date +%s)
until bash -c "$READY_CMD" 2>/dev/null; do
    [ $(( $(date +%s) - start )) -ge "$MAX_WAIT_S" ] && break
    sleep 0.3
done
sleep "$(awk "BEGIN{print $SETTLE_MS/1000}")"
echo 1 > "$OUT"
