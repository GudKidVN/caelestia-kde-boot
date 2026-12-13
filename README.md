# Caelestia KDE Boot

> A complete boot experience for [Caelestia KDE](https://github.com/caelestia-kde/caelestia): animated Plymouth splash, a synced startup sound, and a smooth black-to-desktop transition after login.

**English** · [Tiếng Việt](README.vi.md)

> [!NOTE]
> This is an unofficial, community-made add-on. It is not affiliated with or endorsed by the Caelestia, Caelestia KDE or KDE projects. The logo animation comes from the Caelestia KDE repository (GPL-3.0-or-later).

![Boot animation preview](docs/boot-preview.gif)

## What you get

| Part | What it does | Needs root |
|---|---|---|
| **Plymouth theme** | "Caelestia KDE" fades in, the letters collapse toward the centre, the animated logo bursts in (blur-in, two spins, bounce, stars pop, KDE badge pops), holds, then shrinks away. Plays once. LUKS password prompt included. | yes |
| **Boot sound** *(optional)* | A synthesized soundtrack timed to the animation. The splash stays black until audio is ready, then animation and sound start at the same instant. | yes |
| **Login transition** *(optional)* | Replaces the KDE logo splash with plain black, waits until the Caelestia shell is running, then opens the desktop with a zoom-in iris and fade. | no |

Full sequence (about 6.8 s):

![Filmstrip of the boot animation](docs/boot-filmstrip.png)

Login transition (illustrative, over a mock desktop):

![Login reveal preview](docs/login-reveal-preview.gif)

A video with sound is in [`docs/boot-preview.mp4`](docs/boot-preview.mp4).

## Requirements

- Linux with **systemd** and **Plymouth** (`plymouth` package)
- KDE Plasma 6 on **Wayland** (the login transition assumes Plasma's systemd startup)
- For the sound: `alsa-utils` (`aplay`)
- For the login transition: Qt 6 declarative (`qt6-declarative`, provides `qml6`)
- Tested on CachyOS (Arch-based) with GRUB and an Intel iGPU. Other distros should work but are not tested, see [Status](#status).

## Install

Clone the repo and run the parts you want, in this order.

```bash
git clone https://github.com/<your-user>/caelestia-kde-boot.git
cd caelestia-kde-boot
```

> [!WARNING]
> Steps 1 and 2 change your initramfs and bootloader settings. A mistake here can leave the system unable to boot, or unable to unlock an encrypted disk. Before you start: back up `/etc/mkinitcpio.conf` and your bootloader config, make sure you can reach a text console (Ctrl+Alt+F3) or have a live USB at hand, and do not reboot until every install command has finished without errors. With LUKS, the `plymouth` hook must come **before** `encrypt` (or `sd-encrypt`).

### Quick install (everything in one command)

```bash
./install-all.sh      # as your normal user; it calls sudo itself
reboot
```

It detects your distro and GPU, **shows a plan, and asks before changing anything**. Then it installs missing packages (full support for pacman; on apt/dnf it installs `plymouth` and `alsa-utils` only), adds `quiet splash` to GRUB, adds the `plymouth` hook and your GPU module to `/etc/mkinitcpio.conf`, and runs steps 1, 2 and 3 below. Every file it edits is backed up next to the original as `*.bak-caelestia-<timestamp>`, and re-running it does not duplicate entries.

| Option | Effect |
|---|---|
| `--dry-run` | Print the plan and every command without changing anything. Try this first. |
| `--yes` | Skip the confirmation question. |
| `--no-sound` / `--no-login` | Skip the boot sound / the login transition. |
| `--device plughw:CARD=PCH,DEV=0` | Force the ALSA output for the sound. |

It does **not** touch systemd-boot, Limine, dracut or initramfs-tools settings, and it does not add `nvidia_drm.modeset=1` for NVIDIA; do those by hand (see the steps below). To remove everything it installed: `./uninstall-all.sh` (it does not revert the GRUB/mkinitcpio edits; restore the `.bak-caelestia-*` backups if you want that).

<details>
<summary>The same thing as one copy-paste block (Arch / CachyOS, GRUB, mkinitcpio)</summary>

Run this **once** on a system that has not been set up yet, and replace `i915` with your GPU module. Skip the GRUB line if your command line already has `quiet splash`, and skip the hook line if the `plymouth` hook is already there; running a line twice would add the entry twice.

```bash
sudo pacman -S --needed plymouth alsa-utils qt6-declarative
sudo cp /etc/default/grub /etc/default/grub.bak && sudo cp /etc/mkinitcpio.conf /etc/mkinitcpio.conf.bak
sudo sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=[\"'])/\1quiet splash /" /etc/default/grub
sudo sed -i -E '/^HOOKS=/ s/\b(udev|systemd)\b/\1 plymouth/' /etc/mkinitcpio.conf
sudo sed -i -E 's/^MODULES=\(([^)]*)\)/MODULES=(\1 i915)/' /etc/mkinitcpio.conf
sudo grub-mkconfig -o /boot/grub/grub.cfg
sudo ./install.sh && sudo ./install-sound.sh && ./install-login.sh
reboot
```

</details>

Prefer to understand each step? Follow the manual steps below.

### 1. Boot splash (Plymouth)

Install Plymouth if you do not have it:

```bash
sudo pacman -S plymouth        # Arch / CachyOS / Manjaro
sudo apt install plymouth      # Debian / Ubuntu
sudo dnf install plymouth      # Fedora
```

Enable the splash in your kernel command line by adding `quiet splash`. With GRUB, edit `/etc/default/grub`:

```
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
```

then regenerate the config (`sudo grub-mkconfig -o /boot/grub/grub.cfg`, or `sudo update-grub` on Debian/Ubuntu). For systemd-boot, Limine and others, add the same two words to that bootloader's kernel options.

**Arch / CachyOS (mkinitcpio) only:** add the `plymouth` hook to `/etc/mkinitcpio.conf`, right after `udev` (after `systemd` if your hooks use it), and before `encrypt` if you use LUKS:

```
HOOKS=(base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)
```

Load your GPU driver early so Plymouth starts on the real driver (this prevents a black flash and the animation restarting). In the same file:

```
MODULES=(i915)        # Intel;  AMD: amdgpu;  NVIDIA: nvidia nvidia_modeset nvidia_uvm nvidia_drm
```

NVIDIA also needs `nvidia_drm.modeset=1` on the kernel command line. Find your driver with `lspci -k | grep -A3 -i vga`.

Dracut (Fedora): `echo 'add_drivers+=" i915 "' | sudo tee /etc/dracut.conf.d/gpu.conf`. Debian/Ubuntu: add the module to `/etc/initramfs-tools/modules`.

Then install the theme (this also rebuilds the initramfs):

```bash
sudo ./install.sh
```

> [!NOTE]
> `sudo ./install.sh` rebuilds the initramfs, which takes anywhere from a few seconds to about a minute. Let it finish; do not interrupt it.

Preview without rebooting, from a text console (Ctrl+Alt+F3, log in): `sudo ./preview.sh`. Then reboot.

### 2. Boot sound (optional)

Plymouth cannot play audio, so a systemd service plays the soundtrack and tells Plymouth to start at the same moment.

```bash
sudo pacman -S alsa-utils      # or apt/dnf install alsa-utils
sudo ./install-sound.sh        # auto-detects the sound card
```

If auto-detection picks the wrong output, pass an ALSA device: `sudo ./install-sound.sh plughw:CARD=PCH,DEV=0` (list cards with `aplay -l`).

> [!IMPORTANT]
> Install the theme (step 1) first. The sound installer edits the installed theme and rebuilds the initramfs again.

> [!CAUTION]
> With sound installed, the login screen waits until the animation and sound have finished (about 8 seconds after audio becomes ready). If you do not want that delay, see [Troubleshooting](#troubleshooting).

Install the theme (step 1) **before** the sound. If you reinstall the theme later, `install.sh` keeps the synced mode on automatically.

### 3. Login transition (optional)

> [!IMPORTANT]
> Run this as your normal user, **not** with `sudo`. It installs into your home directory and your user's systemd; running it as root would set it up for the wrong account.

Run as your normal user, **not** with sudo:

```bash
./install-login.sh
```

Log out and back in. Try the effect any time without logging out; the installer prints the exact test command.

## Configure

| What | Where |
|---|---|
| Animation timing, text layout | constants at the top of `caelestia/caelestia.script` (then `sudo ./install.sh`) |
| Black wait before the animation when sound is installed | `WAIT_TIMEOUT` in `caelestia/caelestia.script` (seconds, default 6) |
| What counts as "shell ready", extra settle time | `~/.config/caelestia-boot/fade.conf` (`READY_CMD`, `SETTLE_MS`, `MAX_WAIT_S`) |
| Length / feel of the login reveal | `minHoldMs`, `maxWaitMs`, `revealMs` in `~/.local/share/caelestia-boot/fade.qml` |

The login transition detects the shell by looking for the Quickshell process (Caelestia KDE runs on Quickshell). Check yours with `pgrep -a quickshell`; if the process has another name, change `READY_CMD`.

## Uninstall

```bash
sudo ./uninstall-sound.sh     # sound, back to starting the animation immediately
./uninstall-login.sh          # login transition (as your user)
sudo ./uninstall.sh           # Plymouth theme; asks which theme to switch back to (e.g. bgrt, spinner)
```

Or all at once: `./uninstall-all.sh [fallback-theme]`.

## Troubleshooting

**Black screen, no logo, but there is sound.** The animation is waiting for a signal that never arrived. Check that the installed service is the synced one and the theme flag matches:

```bash
grep WAIT_FOR_SOUND /usr/share/plymouth/themes/caelestia/caelestia.script
grep caelestia-go /etc/systemd/system/caelestia-bootsound.service
journalctl -b -u caelestia-bootsound.service
```

If the second command prints nothing, you have an old service: run `sudo ./install-sound.sh` again, or switch back with `sudo ./uninstall-sound.sh`.

**Black flash at the start, or the animation restarts.** Plymouth is switching from the firmware framebuffer to the real GPU driver mid-boot. Load the GPU driver early (see step 1), rebuild the initramfs, reboot.

**No sound / `audio open error: Host is down`.** The default ALSA device goes through PipeWire, which is not running yet at boot. Use a hardware device: `sudo ./install-sound.sh plughw:CARD=<name>,DEV=0`.

**Login screen appears late.** The sound service runs before `plymouth-quit.service` so the whole sequence can finish. To skip that wait, remove the `Before=plymouth-quit.service` line from `/etc/systemd/system/caelestia-bootsound.service` and run `sudo systemctl daemon-reload`.

**Choppy animation on an old CPU.** The logo is 240 pre-rendered PNG frames at 50 fps. Rebuild smaller ones with `python3 tools/render_logo_frames.py --small` (256-colour, about 1.7 MB instead of about 9 MB), then `sudo ./install.sh`.

**No login transition.** `systemctl --user status caelestia-fade.service caelestia-fade-ready.service`, and confirm `qml6` exists (`command -v qml6`).

## How it works

- **Plymouth theme** (`caelestia/`): a `script`-module theme. Text is one PNG per letter (so letters can collapse individually). The logo is a pre-rendered PNG sequence, played once by frame index, which avoids rotating and scaling images on the CPU during boot.
- **Frames**: `tools/render_logo_frames.py` seeks the CSS animation inside `logo-animated.svg` with headless Chromium and screenshots each frame at 50 fps, then builds the shrink-away outro in Pillow.
- **Sync**: with `WAIT_FOR_SOUND = 1` the script stays black until it receives `plymouth update --status=caelestia-go`. The sound service sends that and starts `aplay` in the same unit, so both start together. If no signal arrives within `WAIT_TIMEOUT`, the animation starts anyway.
- **Soundtrack**: synthesized in `tools/make_sound.py` (numpy/scipy), with events placed to match the animation timeline.
- **Login transition** (`login/`): `ksplashqml` exits the instant the desktop reports ready, so a splash theme cannot fade itself out. Instead, a black splash covers the login, and a click-through full-screen QML overlay (started right after KWin) holds black until `wait-ready.sh` signals that the shell is up, then plays the iris reveal.

## Project layout

```
caelestia/     Plymouth theme (script, per-letter PNGs, logo frames, LUKS prompt images)
sound/         soundtrack + systemd service template
login/         black KDE splash, QML overlay, shell waiter, systemd user units
tools/         asset generators (letters, frames, sound) and the source SVG
docs/          previews
install-all.sh  one-shot installer (see Quick install)
*.sh           installers / uninstallers
```

Rebuild assets (needs `python3`, `pillow`, `numpy`, `scipy`; frames also need `playwright` with Chromium):

```bash
python3 tools/gen_assets.py          # letters, password prompt images
python3 tools/make_sound.py          # soundtrack
python3 tools/render_logo_frames.py  # logo frames (add --small for 256-colour PNGs)
```

`tools/gen_assets.py` renders text with Inter Bold; change `FONT` to a font path on your system.

## Status

Verified on **CachyOS, Intel HD 4000 (i915), GRUB**: the Plymouth animation and a startup chime play at boot. The following were built and unit-tested in isolation but **have not yet been confirmed on real hardware**: the synced sound mode, the login black splash, and the login iris transition. Please open an issue with `journalctl` output if something misbehaves, especially on Wayland setups other than Plasma 6, other GPUs, or dracut-based distros.

## Credits and license

- [Caelestia KDE](https://github.com/caelestia-kde/caelestia) (KDE port lead [ladybug-me](https://github.com/ladybug-me), maintainer [0xSolanaceae](https://github.com/0xSolanaceae)) and the original [Caelestia shell](https://github.com/caelestia-dots/shell) by [soramanew](https://github.com/soramanew): the design language and the logo/animation this theme is built on.
- Text is rendered with [Inter](https://rsms.me/inter/) (SIL Open Font License); only the rendered PNGs are included.
- Licensed under **GPL-3.0-or-later**, matching the Caelestia KDE repository the logo and animation are taken from. See [LICENSE](LICENSE).
