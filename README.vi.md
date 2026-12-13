# Caelestia KDE Boot

> Trọn bộ trải nghiệm khởi động cho [Caelestia KDE](https://github.com/caelestia-kde/caelestia): màn hình boot Plymouth có hoạt ảnh, âm thanh khởi động khớp hoạt ảnh, và hiệu ứng chuyển mượt từ màn đen vào desktop sau khi đăng nhập.

[English](README.md) · **Tiếng Việt**

> [!NOTE]
> Đây là bản bổ sung không chính thức do cộng đồng làm, không liên kết với hay được xác nhận bởi dự án Caelestia, Caelestia KDE hay KDE. Logo và hoạt ảnh logo lấy từ repo Caelestia KDE (GPL-3.0-or-later).

![Xem trước hoạt ảnh boot](docs/boot-preview.gif)

## Bạn nhận được gì

| Phần | Làm gì | Cần root |
|---|---|---|
| **Theme Plymouth** | Chữ "Caelestia KDE" hiện dần, các chữ thu vào giữa, logo động bung ra (nhòe rõ dần, xoay 2 vòng, nảy, sao bật ra, huy hiệu KDE nảy), giữ một lúc rồi thu nhỏ biến mất. Chạy một lần. Có sẵn khung nhập mật khẩu LUKS. | có |
| **Âm thanh boot** *(tùy chọn)* | Bản nhạc tổng hợp khớp với hoạt ảnh. Màn hình giữ đen đến khi âm thanh sẵn sàng, rồi hoạt ảnh và tiếng bắt đầu cùng lúc. | có |
| **Chuyển cảnh sau đăng nhập** *(tùy chọn)* | Thay splash logo của KDE bằng màn đen, chờ đến khi Caelestia shell chạy, rồi mở desktop bằng hiệu ứng vòng sáng phóng vào kèm mờ dần. | không |

Toàn bộ trình tự (khoảng 6,8 giây):

![Các khung hình của hoạt ảnh boot](docs/boot-filmstrip.png)

Chuyển cảnh sau đăng nhập (minh họa trên desktop giả):

![Xem trước hiệu ứng mở desktop](docs/login-reveal-preview.gif)

Video có tiếng nằm ở [`docs/boot-preview.mp4`](docs/boot-preview.mp4).

## Yêu cầu

- Linux dùng **systemd** và **Plymouth** (gói `plymouth`)
- KDE Plasma 6 chạy **Wayland** (phần chuyển cảnh dựa vào cách Plasma khởi động bằng systemd)
- Cho âm thanh: `alsa-utils` (`aplay`)
- Cho chuyển cảnh đăng nhập: Qt 6 declarative (`qt6-declarative`, cung cấp `qml6`)
- Đã thử trên CachyOS (nền Arch) với GRUB và card đồ họa Intel tích hợp. Các distro khác có thể chạy được nhưng chưa thử, xem [Tình trạng](#tình-trạng).

## Cài đặt

Clone repo và chạy các phần bạn muốn theo đúng thứ tự dưới đây.

```bash
git clone https://github.com/<ten-ban>/caelestia-kde-boot.git
cd caelestia-kde-boot
```

> [!WARNING]
> Bước 1 và 2 thay đổi initramfs và cấu hình bootloader. Làm sai có thể khiến máy không khởi động được, hoặc không mở khóa được ổ đĩa mã hóa. Trước khi bắt đầu: sao lưu `/etc/mkinitcpio.conf` và cấu hình bootloader, đảm bảo bạn vào được console văn bản (Ctrl+Alt+F3) hoặc có sẵn USB live, và chỉ khởi động lại khi mọi lệnh cài đã chạy xong không báo lỗi. Với LUKS, hook `plymouth` phải đứng **trước** `encrypt` (hoặc `sd-encrypt`).

### Cài nhanh (một lệnh làm tất cả)

```bash
./install-all.sh      # chạy bằng user thường, script tự gọi sudo
reboot
```

Script tự nhận biết distro và card đồ họa, **hiển thị kế hoạch và hỏi xác nhận trước khi thay đổi bất cứ thứ gì**. Sau đó nó cài các gói còn thiếu (hỗ trợ đầy đủ pacman; với apt/dnf chỉ cài `plymouth` và `alsa-utils`), thêm `quiet splash` vào GRUB, thêm hook `plymouth` và module card đồ họa vào `/etc/mkinitcpio.conf`, rồi chạy bước 1, 2, 3 bên dưới. Mọi file bị sửa đều được sao lưu cạnh file gốc dưới tên `*.bak-caelestia-<thời gian>`, và chạy lại không bị thêm trùng.

| Tùy chọn | Tác dụng |
|---|---|
| `--dry-run` | In kế hoạch và mọi lệnh mà không thay đổi gì. Nên thử cái này trước. |
| `--yes` | Bỏ qua câu hỏi xác nhận. |
| `--no-sound` / `--no-login` | Bỏ qua âm thanh boot / chuyển cảnh đăng nhập. |
| `--device plughw:CARD=PCH,DEV=0` | Chỉ định đầu ra ALSA cho âm thanh. |

Script **không** đụng vào systemd-boot, Limine, dracut hay initramfs-tools, và không tự thêm `nvidia_drm.modeset=1` cho NVIDIA; những phần này hãy làm tay (xem các bước bên dưới). Để gỡ mọi thứ đã cài: `./uninstall-all.sh` (không hoàn tác chỉnh sửa GRUB/mkinitcpio; muốn hoàn tác thì khôi phục từ các file `.bak-caelestia-*`).

<details>
<summary>Cùng nội dung đó dưới dạng một khối lệnh copy-paste (Arch / CachyOS, GRUB, mkinitcpio)</summary>

Chạy **một lần** trên hệ thống chưa cài gì, và đổi `i915` thành module card đồ họa của bạn. Bỏ dòng GRUB nếu cmdline đã có `quiet splash`, bỏ dòng hook nếu hook `plymouth` đã có sẵn; chạy một dòng hai lần sẽ thêm mục trùng.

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

Muốn hiểu từng bước? Làm thủ công theo các bước bên dưới.

### 1. Màn hình boot (Plymouth)

Cài Plymouth nếu chưa có:

```bash
sudo pacman -S plymouth        # Arch / CachyOS / Manjaro
sudo apt install plymouth      # Debian / Ubuntu
sudo dnf install plymouth      # Fedora
```

Bật splash trong kernel bằng cách thêm `quiet splash`. Với GRUB, mở `/etc/default/grub`:

```
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
```

rồi tạo lại cấu hình (`sudo grub-mkconfig -o /boot/grub/grub.cfg`, hoặc `sudo update-grub` trên Debian/Ubuntu). Với systemd-boot, Limine và các bootloader khác, thêm hai từ đó vào kernel options của bootloader tương ứng.

**Chỉ dành cho Arch / CachyOS (mkinitcpio):** thêm hook `plymouth` vào `/etc/mkinitcpio.conf`, ngay sau `udev` (sau `systemd` nếu bạn dùng hook này), và trước `encrypt` nếu bạn mã hóa ổ đĩa LUKS:

```
HOOKS=(base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)
```

Nạp sớm driver card đồ họa để Plymouth chạy ngay trên driver thật (tránh nháy đen và hoạt ảnh bị chạy lại). Trong cùng file:

```
MODULES=(i915)        # Intel;  AMD: amdgpu;  NVIDIA: nvidia nvidia_modeset nvidia_uvm nvidia_drm
```

NVIDIA cần thêm `nvidia_drm.modeset=1` vào kernel command line. Xem driver của bạn bằng `lspci -k | grep -A3 -i vga`.

Dracut (Fedora): `echo 'add_drivers+=" i915 "' | sudo tee /etc/dracut.conf.d/gpu.conf`. Debian/Ubuntu: thêm tên module vào `/etc/initramfs-tools/modules`.

Sau đó cài theme (lệnh này cũng tự dựng lại initramfs):

```bash
sudo ./install.sh
```

> [!NOTE]
> `sudo ./install.sh` dựng lại initramfs, mất từ vài giây đến khoảng một phút. Hãy đợi nó chạy xong, đừng ngắt giữa chừng.

Xem thử không cần reboot, từ màn hình console (Ctrl+Alt+F3, đăng nhập): `sudo ./preview.sh`. Rồi khởi động lại máy.

### 2. Âm thanh boot (tùy chọn)

Plymouth không phát được âm thanh, nên một dịch vụ systemd sẽ phát nhạc và báo cho Plymouth bắt đầu cùng lúc.

```bash
sudo pacman -S alsa-utils      # hoặc apt/dnf install alsa-utils
sudo ./install-sound.sh        # tự dò card âm thanh
```

Nếu tự dò chọn sai đầu ra, truyền thiết bị ALSA: `sudo ./install-sound.sh plughw:CARD=PCH,DEV=0` (xem danh sách card bằng `aplay -l`).

> [!IMPORTANT]
> Cài theme (bước 1) trước. Bộ cài âm thanh sửa theme đã cài và dựng lại initramfs thêm một lần nữa.

> [!CAUTION]
> Khi đã cài âm thanh, màn hình đăng nhập sẽ đợi hoạt ảnh và tiếng chạy xong (khoảng 8 giây sau khi âm thanh sẵn sàng). Nếu không muốn bị trễ, xem phần [Xử lý sự cố](#xử-lý-sự-cố).

Cài theme (bước 1) **trước** khi cài âm thanh. Nếu sau này cài lại theme, `install.sh` tự giữ chế độ đồng bộ.

### 3. Chuyển cảnh sau đăng nhập (tùy chọn)

> [!IMPORTANT]
> Chạy bằng user thường, **không** dùng `sudo`. Script cài vào thư mục home và systemd của user, chạy bằng root sẽ cài nhầm sang tài khoản root.

Chạy bằng user thường, **không** dùng sudo:

```bash
./install-login.sh
```

Đăng xuất rồi đăng nhập lại. Bạn có thể thử hiệu ứng bất cứ lúc nào mà không cần đăng xuất, script cài đặt in sẵn lệnh thử.

## Cấu hình

| Muốn chỉnh | Ở đâu |
|---|---|
| Thời gian hoạt ảnh, bố cục chữ | các hằng số ở đầu `caelestia/caelestia.script` (rồi chạy lại `sudo ./install.sh`) |
| Thời gian chờ đen trước hoạt ảnh khi có âm thanh | `WAIT_TIMEOUT` trong `caelestia/caelestia.script` (giây, mặc định 6) |
| Thế nào là "shell đã sẵn sàng", thời gian chờ thêm | `~/.config/caelestia-boot/fade.conf` (`READY_CMD`, `SETTLE_MS`, `MAX_WAIT_S`) |
| Độ dài, cảm giác của hiệu ứng mở desktop | `minHoldMs`, `maxWaitMs`, `revealMs` trong `~/.local/share/caelestia-boot/fade.qml` |

Chuyển cảnh nhận biết shell bằng cách tìm tiến trình Quickshell (Caelestia KDE chạy trên Quickshell). Kiểm tra máy bạn bằng `pgrep -a quickshell`; nếu tiến trình mang tên khác, sửa `READY_CMD`.

## Gỡ cài đặt

```bash
sudo ./uninstall-sound.sh     # âm thanh, hoạt ảnh quay lại chạy ngay
./uninstall-login.sh          # chuyển cảnh đăng nhập (bằng user thường)
sudo ./uninstall.sh           # theme Plymouth; hỏi theme muốn chuyển về (ví dụ bgrt, spinner)
```

Hoặc gỡ một lần: `./uninstall-all.sh [theme-thay-thế]`.

## Xử lý sự cố

**Màn hình đen, không thấy logo, nhưng có tiếng.** Hoạt ảnh đang chờ một tín hiệu không bao giờ đến. Kiểm tra dịch vụ đã cài có phải bản đồng bộ không và cờ trong theme có khớp không:

```bash
grep WAIT_FOR_SOUND /usr/share/plymouth/themes/caelestia/caelestia.script
grep caelestia-go /etc/systemd/system/caelestia-bootsound.service
journalctl -b -u caelestia-bootsound.service
```

Nếu lệnh thứ hai không in ra gì, bạn đang dùng dịch vụ cũ: chạy lại `sudo ./install-sound.sh`, hoặc quay về bằng `sudo ./uninstall-sound.sh`.

**Nháy đen lúc đầu, hoặc hoạt ảnh chạy lại.** Plymouth đang chuyển từ framebuffer của firmware sang driver card đồ họa thật giữa chừng. Nạp sớm driver card (xem bước 1), dựng lại initramfs rồi khởi động lại.

**Không có tiếng / `audio open error: Host is down`.** Thiết bị ALSA mặc định đi qua PipeWire, mà PipeWire chưa chạy lúc boot. Dùng thiết bị phần cứng: `sudo ./install-sound.sh plughw:CARD=<tên>,DEV=0`.

**Màn hình đăng nhập hiện muộn.** Dịch vụ âm thanh chạy trước `plymouth-quit.service` để toàn bộ trình tự kịp chạy xong. Muốn bỏ chờ, xóa dòng `Before=plymouth-quit.service` trong `/etc/systemd/system/caelestia-bootsound.service` rồi chạy `sudo systemctl daemon-reload`.

**Hoạt ảnh giật trên CPU cũ.** Logo là 240 khung PNG dựng sẵn, phát ở 50 khung/giây. Dựng bản nhẹ hơn bằng `python3 tools/render_logo_frames.py --small` (256 màu, khoảng 1,7 MB thay vì khoảng 9 MB), rồi `sudo ./install.sh`.

**Không thấy chuyển cảnh đăng nhập.** Chạy `systemctl --user status caelestia-fade.service caelestia-fade-ready.service`, và kiểm tra có `qml6` không (`command -v qml6`).

## Cách hoạt động

- **Theme Plymouth** (`caelestia/`): theme dùng module `script`. Chữ là mỗi ký tự một ảnh PNG (để từng chữ thu vào riêng). Logo là chuỗi PNG dựng sẵn, phát một lần theo số thứ tự khung, nhờ vậy lúc boot CPU không phải xoay và co giãn ảnh.
- **Các khung hình**: `tools/render_logo_frames.py` tua hoạt ảnh CSS bên trong `logo-animated.svg` bằng Chromium headless và chụp từng khung ở 50 fps, sau đó dựng đoạn thu nhỏ cuối bằng Pillow.
- **Đồng bộ**: khi `WAIT_FOR_SOUND = 1`, script giữ đen cho đến khi nhận `plymouth update --status=caelestia-go`. Dịch vụ âm thanh gửi tín hiệu này rồi chạy `aplay` trong cùng một unit, nên hai bên bắt đầu cùng lúc. Nếu không có tín hiệu trong `WAIT_TIMEOUT`, hoạt ảnh vẫn tự chạy.
- **Âm thanh**: được tổng hợp trong `tools/make_sound.py` (numpy/scipy), các âm đặt khớp theo dòng thời gian hoạt ảnh.
- **Chuyển cảnh đăng nhập** (`login/`): `ksplashqml` thoát ngay khi desktop báo sẵn sàng, nên một theme splash không thể tự mờ dần. Vì vậy một splash đen phủ lúc đăng nhập, và một lớp phủ QML toàn màn hình (cho chuột xuyên qua, chạy ngay sau KWin) giữ đen đến khi `wait-ready.sh` báo shell đã lên, rồi mới chạy hiệu ứng mở vòng sáng.

## Cấu trúc dự án

```
caelestia/     theme Plymouth (script, PNG từng chữ, khung logo, ảnh khung nhập mật khẩu)
sound/         bản nhạc + mẫu dịch vụ systemd
login/         splash đen của KDE, lớp phủ QML, script chờ shell, unit systemd của user
tools/         công cụ tạo asset (chữ, khung hình, âm thanh) và file SVG gốc
docs/          ảnh/video xem trước
install-all.sh  cài một lệnh (xem Cài nhanh)
*.sh           script cài đặt / gỡ cài đặt
```

Dựng lại asset (cần `python3`, `pillow`, `numpy`, `scipy`; riêng khung logo cần thêm `playwright` kèm Chromium):

```bash
python3 tools/gen_assets.py          # chữ, ảnh khung nhập mật khẩu
python3 tools/make_sound.py          # bản nhạc
python3 tools/render_logo_frames.py  # khung logo (thêm --small để ra PNG 256 màu)
```

`tools/gen_assets.py` vẽ chữ bằng Inter Bold; đổi `FONT` thành đường dẫn font có trên máy bạn.

## Tình trạng

Đã xác nhận trên **CachyOS, Intel HD 4000 (i915), GRUB**: hoạt ảnh Plymouth và chuông khởi động phát được lúc boot. Các phần sau đã được dựng và kiểm tra riêng lẻ nhưng **chưa được xác nhận trên máy thật**: chế độ âm thanh đồng bộ, splash đen sau đăng nhập, và hiệu ứng mở vòng sáng sau đăng nhập. Nếu có gì chạy sai, hãy mở issue kèm kết quả `journalctl`, đặc biệt trên cấu hình Wayland khác Plasma 6, card đồ họa khác, hoặc distro dùng dracut.

## Ghi công và giấy phép

- [Caelestia KDE](https://github.com/caelestia-kde/caelestia) (trưởng nhóm port KDE [ladybug-me](https://github.com/ladybug-me), maintainer [0xSolanaceae](https://github.com/0xSolanaceae)) và [Caelestia shell](https://github.com/caelestia-dots/shell) gốc của [soramanew](https://github.com/soramanew): ngôn ngữ thiết kế, logo và hoạt ảnh mà theme này dựa vào.
- Chữ được vẽ bằng font [Inter](https://rsms.me/inter/) (SIL Open Font License); repo chỉ chứa các ảnh PNG đã vẽ.
- Phát hành theo **GPL-3.0-or-later**, khớp với repo Caelestia KDE nơi lấy logo và hoạt ảnh. Xem [LICENSE](LICENSE).
