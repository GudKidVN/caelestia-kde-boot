#!/usr/bin/env bash
# Caelestia KDE Boot: one-shot installer.
# Run as your NORMAL user (it calls sudo itself for the root parts).
#
#   ./install-all.sh [--yes] [--dry-run] [--no-sound] [--no-login] [--device ALSA_DEVICE]
#
# It: installs missing packages (pacman only; apt/dnf: plymouth + alsa-utils), adds `quiet splash` to GRUB,
# adds the plymouth hook and your GPU module to mkinitcpio, then runs install.sh, install-sound.sh, install-login.sh.
# Every file it edits is backed up first (*.bak-caelestia-<timestamp>). It shows the plan and asks before touching anything.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GRUB_DEFAULT_FILE="${GRUB_DEFAULT_FILE:-/etc/default/grub}"
MKINITCPIO_CONF="${MKINITCPIO_CONF:-/etc/mkinitcpio.conf}"
YES=0; DRY=0; DO_SOUND=1; DO_LOGIN=1; DEVICE=""
STAMP="$(date +%Y%m%d%H%M%S)"

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

as_root() {
    if [ "$DRY" = 1 ]; then echo "  [dry-run] $*"; return 0; fi
    if [ "$(id -u)" -eq 0 ] || [ -n "${NO_SUDO:-}" ]; then "$@"; else sudo "$@"; fi
}

# ---------- detection helpers ----------
pkg_manager() {
    if command -v pacman >/dev/null; then echo pacman
    elif command -v apt-get >/dev/null; then echo apt
    elif command -v dnf >/dev/null; then echo dnf
    else echo none; fi
}

gpu_driver() {
    command -v lspci >/dev/null || return 0
    lspci -k 2>/dev/null | awk '/VGA|3D controller|Display controller/{f=1} f && /Kernel driver in use:/{print $5; exit}'
}

gpu_modules() {   # modules to load early for a given driver
    case "$1" in
        i915) echo "i915" ;;
        xe) echo "xe" ;;
        amdgpu) echo "amdgpu" ;;
        nvidia) echo "nvidia nvidia_modeset nvidia_uvm nvidia_drm" ;;
        *) echo "" ;;
    esac
}

# ---------- checks (return 0 when a change is needed) ----------
grub_params_missing() {
    [ -f "$GRUB_DEFAULT_FILE" ] || return 1
    local line p miss=""
    line="$(grep -E '^GRUB_CMDLINE_LINUX_DEFAULT=' "$GRUB_DEFAULT_FILE" || true)"
    [ -n "$line" ] || return 1
    for p in quiet splash; do
        echo "$line" | grep -qE "[\"' ]$p([\"' ]|\$)" || miss="$miss $p"
    done
    [ -n "$miss" ] && { echo "${miss# }"; return 0; }
    return 1
}

hook_missing() {
    [ -f "$MKINITCPIO_CONF" ] || return 1
    grep -qE '^HOOKS=.*\bplymouth\b' "$MKINITCPIO_CONF" && return 1
    return 0
}

modules_missing() {   # args: list of modules; prints the missing ones
    [ -f "$MKINITCPIO_CONF" ] || return 1
    local m miss=""
    for m in "$@"; do
        grep -qE "^MODULES=\(.*\b$m\b.*\)" "$MKINITCPIO_CONF" || miss="$miss $m"
    done
    [ -n "$miss" ] && { echo "${miss# }"; return 0; }
    return 1
}

# ---------- edits (idempotent; backup is made once per file by the caller) ----------
backup() { as_root cp -a "$1" "$1.bak-caelestia-$STAMP"; echo "  backup: $1.bak-caelestia-$STAMP"; }

add_grub_params() {
    local f="$GRUB_DEFAULT_FILE" p line
    for p in quiet splash; do
        line="$(grep -E '^GRUB_CMDLINE_LINUX_DEFAULT=' "$f")"
        echo "$line" | grep -qE "[\"' ]$p([\"' ]|\$)" && continue
        as_root sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=[\"'])/\\1$p /" "$f"
    done
    as_root sed -i -E "/^GRUB_CMDLINE_LINUX_DEFAULT=/ s/ +([\"'])\$/\\1/" "$f"   # tidy trailing space
}

add_plymouth_hook() {
    local f="$MKINITCPIO_CONF"
    grep -qE '^HOOKS=.*\bplymouth\b' "$f" && return 0
    if ! grep -qE '^HOOKS=.*\b(udev|systemd)\b' "$f"; then
        warn "No 'udev' or 'systemd' hook found in $f: add the plymouth hook by hand (see README)."
        return 1
    fi
    as_root sed -i -E '/^HOOKS=/ s/\b(udev|systemd)\b/\1 plymouth/' "$f"
}

add_modules() {
    local f="$MKINITCPIO_CONF" m
    for m in "$@"; do
        grep -qE "^MODULES=\(.*\b$m\b.*\)" "$f" && continue
        as_root sed -i -E "s/^MODULES=\(([^)]*)\)/MODULES=(\\1 $m)/" "$f"
    done
    as_root sed -i -E '/^MODULES=/ { s/\( +/(/; s/ +\)/)/; s/  +/ /g }' "$f"
}

regen_grub() {
    if command -v update-grub >/dev/null; then as_root update-grub
    elif [ -d /boot/grub2 ]; then as_root grub2-mkconfig -o /boot/grub2/grub.cfg
    else as_root grub-mkconfig -o /boot/grub/grub.cfg; fi
}

main() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --yes|-y) YES=1 ;;
            --dry-run) DRY=1 ;;
            --no-sound) DO_SOUND=0 ;;
            --no-login) DO_LOGIN=0 ;;
            --device) DEVICE="${2:?--device needs a value}"; shift ;;
            -h|--help) sed -n '2,10p' "${BASH_SOURCE[0]}"; exit 0 ;;
            *) die "Unknown option: $1 (see --help)" ;;
        esac
        shift
    done
    [ "$(id -u)" -ne 0 ] || die "Run as your normal user, without sudo (the script calls sudo itself)."

    local PM drv mods pkgs=() need_grub="" need_hook=0 need_mods=""
    PM="$(pkg_manager)"
    drv="$(gpu_driver || true)"; mods="$(gpu_modules "${drv:-}")"

    # ----- plan -----
    command -v plymouth-set-default-theme >/dev/null || pkgs+=(plymouth)
    if [ "$DO_SOUND" = 1 ]; then command -v aplay >/dev/null || pkgs+=(alsa-utils); fi
    if [ "$DO_LOGIN" = 1 ] && [ "$PM" = pacman ]; then
        command -v qml6 >/dev/null || [ -x /usr/lib/qt6/bin/qml ] || pkgs+=(qt6-declarative)
    fi
    need_grub="$(grub_params_missing || true)"
    hook_missing && need_hook=1
    [ -n "$mods" ] && need_mods="$(modules_missing $mods || true)"

    say "Plan"
    echo "  distro package manager : $PM"
    echo "  GPU driver in use      : ${drv:-unknown}"
    [ ${#pkgs[@]} -gt 0 ] && echo "  install packages       : ${pkgs[*]}" || echo "  packages               : nothing to install"
    if [ -f "$GRUB_DEFAULT_FILE" ]; then
        [ -n "$need_grub" ] && echo "  GRUB                   : add '$need_grub' to GRUB_CMDLINE_LINUX_DEFAULT, regenerate grub.cfg" || echo "  GRUB                   : already has quiet splash"
    else
        echo "  bootloader             : $GRUB_DEFAULT_FILE not found (systemd-boot/Limine?): add 'quiet splash' to its kernel options yourself"
    fi
    if [ -f "$MKINITCPIO_CONF" ]; then
        [ "$need_hook" = 1 ] && echo "  mkinitcpio             : add 'plymouth' hook after udev/systemd" || echo "  mkinitcpio             : plymouth hook already present"
        [ -n "$need_mods" ] && echo "  mkinitcpio MODULES     : add $need_mods" || echo "  mkinitcpio MODULES     : nothing to add"
    else
        echo "  initramfs              : no $MKINITCPIO_CONF (dracut/initramfs-tools?): GPU module and hooks are not touched"
    fi
    echo "  theme                  : sudo ./install.sh"
    [ "$DO_SOUND" = 1 ] && echo "  boot sound             : sudo ./install-sound.sh ${DEVICE}" || echo "  boot sound             : skipped"
    [ "$DO_LOGIN" = 1 ] && echo "  login transition       : ./install-login.sh (as $USER)" || echo "  login transition       : skipped"
    [ "$drv" = nvidia ] && warn "NVIDIA: also add nvidia_drm.modeset=1 to your kernel command line (not done automatically)."
    echo
    warn "This edits boot configuration. Backups are made next to each edited file. Keep a live USB or text console (Ctrl+Alt+F3) handy."
    if [ "$YES" != 1 ] && [ "$DRY" != 1 ]; then
        read -r -p "Proceed? [y/N] " ans
        case "$ans" in y|Y|yes|YES) ;; *) die "Cancelled, nothing was changed." ;; esac
    fi
    [ "$DRY" = 1 ] || sudo -v

    # ----- do it -----
    if [ ${#pkgs[@]} -gt 0 ]; then
        say "Installing packages: ${pkgs[*]}"
        case "$PM" in
            pacman) as_root pacman -S --needed --noconfirm "${pkgs[@]}" ;;
            apt) as_root apt-get install -y "${pkgs[@]}" ;;
            dnf) as_root dnf install -y "${pkgs[@]}" ;;
            *) warn "Unknown package manager: install ${pkgs[*]} yourself." ;;
        esac
    fi

    if [ -n "$need_grub" ]; then
        say "Updating GRUB"
        backup "$GRUB_DEFAULT_FILE"; add_grub_params; regen_grub
    fi

    if [ "$need_hook" = 1 ] || [ -n "$need_mods" ]; then
        say "Updating $MKINITCPIO_CONF"
        backup "$MKINITCPIO_CONF"
        [ "$need_hook" = 1 ] && { add_plymouth_hook || true; }
        [ -n "$need_mods" ] && add_modules $need_mods
    fi

    say "Installing the Plymouth theme"
    as_root "$ROOT/install.sh"

    if [ "$DO_SOUND" = 1 ]; then
        say "Installing the boot sound"
        as_root "$ROOT/install-sound.sh" ${DEVICE:+"$DEVICE"} || warn "Sound install failed; the splash still works without it."
    fi
    if [ "$DO_LOGIN" = 1 ]; then
        say "Installing the login transition"
        if [ "$DRY" = 1 ]; then echo "  [dry-run] $ROOT/install-login.sh"
        else "$ROOT/install-login.sh" || warn "Login transition install failed (needs qml6 and Plasma 6)."; fi
    fi

    say "Done. Reboot to see it:  reboot"
}

[ -n "${INSTALL_ALL_SOURCE_ONLY:-}" ] || main "$@"
