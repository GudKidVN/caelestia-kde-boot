#!/usr/bin/env python3
"""Generate PNG assets for the Caelestia KDE Plymouth theme.
Output: caelestia/t-XX.png (one PNG per letter), bullet.png, entry.png
Edit the settings below and re-run. Requires Pillow."""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "caelestia")
TEXT = "Caelestia KDE"
KDE_FROM = 10                         # index of first letter drawn in accent color (K of "KDE")
FONT = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"
FONT_SIZE = 110                       # designed for a 1080p screen
WHITE = (226, 244, 242)
ACCENT = (102, 206, 198)              # teal sampled from the logo
SS = 4

def make_letters():
    font = ImageFont.truetype(FONT, FONT_SIZE)
    asc, desc = font.getmetrics()
    H, pad = asc + desc, 6
    files = []
    for i, ch in enumerate(TEXT):
        if ch == " ":
            continue
        adv = math.ceil(font.getlength(ch))
        img = Image.new("RGBA", (adv + pad * 2, H), (0, 0, 0, 0))
        col = ACCENT if i >= KDE_FROM else WHITE
        ImageDraw.Draw(img).text((pad, 0), ch, font=font, fill=col + (255,))
        files.append(img)
    return files

def make_bullet(size=22):
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(img).ellipse((s * .15, s * .15, s * .85, s * .85), fill=ACCENT + (255,))
    return img.resize((size, size), Image.LANCZOS)

def make_box(w=420, h=46):
    s = (w * SS, h * SS)
    img = Image.new("RGBA", s, (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle((0, 0, s[0] - 1, s[1] - 1), radius=s[1] // 2,
                                          fill=(255, 255, 255, 18), outline=ACCENT + (120,), width=2 * SS)
    return img.resize((w, h), Image.LANCZOS)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    letters = make_letters()
    for i, im in enumerate(letters):
        im.save(f"{OUT}/t-{i:02d}.png")
    make_bullet().save(f"{OUT}/bullet.png")
    make_box().save(f"{OUT}/entry.png")
    print(f"{len(letters)} letter images, bullet and entry box generated in {OUT}")
