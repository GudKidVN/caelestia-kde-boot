#!/usr/bin/env python3
"""Render the CSS animation inside logo-animated.svg to PNG frames with headless Chromium
(pip install playwright pillow; playwright install chromium), then build the hold + outro frames.
Options: --outro-only (re-use existing intro/hold frames), --small (256-colour PNGs, ~1.7 MB instead of ~9 MB)
Output: caelestia/l-000.png ... l-NNN.png   (50 fps, canvas 440x400, rotation pivot = canvas centre)"""
import math, os, re, sys
from PIL import Image
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "caelestia")
FPS = 50
CW, CH = 440, 400            # canvas (designed for a 1080p screen)
K = 2.4                      # svg user unit -> px  (logo ~346px wide)
PIVOT = (64.0, 45.19)        # transform-origin used by the svg animation
VB = (-8.0, -8.0)            # viewBox origin
INTRO_S, HOLD_S, OUTRO_S = 2.5, 1.0, 1.3
LOGO_DY = -19                # px: logo's visual centre is 19px below the pivot (see caelestia.script)

def sm(x): return 0.5 - 0.5 * math.cos(math.pi * x)
def seg(t, a, b): return max(0.0, min(1.0, (t - a) / (b - a)))

svg = open(os.path.join(HERE, "logo-animated.svg"), encoding="utf-8").read()
svg = re.sub(r'<svg ', '<svg style="position:absolute;overflow:visible;left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx" '
             % (CW / 2 - (PIVOT[0] - VB[0]) * K, CH / 2 - (PIVOT[1] - VB[1]) * K, 144 * K, 128 * K), svg, 1)
html = f'<html><body style="margin:0;background:transparent"><div style="position:relative;width:{CW}px;height:{CH}px;overflow:visible">{svg}</div></body></html>'

n_in, n_hold, n_out = round(INTRO_S * FPS), round(HOLD_S * FPS), round(OUTRO_S * FPS)
LAST_HOLD = n_in + n_hold - 1
frames = []

def render_intro_and_hold():
    out = []
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page(viewport={"width": CW, "height": CH})
        pg.set_content(html)
        pg.evaluate("document.getAnimations().forEach(a=>a.pause())")
        for i in range(n_in + n_hold):
            pg.evaluate(f"document.getAnimations().forEach(a=>a.currentTime={i * 1000.0 / FPS})")
            pg.screenshot(path="/tmp/raw/f.png", omit_background=True, clip={"x": 0, "y": 0, "width": CW, "height": CH})
            out.append(Image.open("/tmp/raw/f.png").convert("RGBA").copy())
        b.close()
    return out

def build_outro(last):
    """Shrink + fade only (no rotation), towards the logo's visual centre."""
    ccx, ccy = CW / 2, CH / 2 - LOGO_DY          # visual centre in canvas coordinates
    out = []
    for k in range(n_out):
        lo = (k + 1) / n_out
        s = max(1 - sm(lo), 0.0)
        alpha = 1 - sm(seg(lo, 0.55, 1.0))
        canvas = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
        if s * min(CW, CH) >= 2 and alpha >= 0.004:
            im = last.resize((max(2, round(CW * s)), max(2, round(CH * s))), Image.LANCZOS)
            im.putalpha(im.getchannel("A").point(lambda v: int(v * alpha)))
            canvas.alpha_composite(im, (round(ccx - ccx * s), round(ccy - ccy * s)))
        out.append(canvas)
    return out

if "--outro-only" in sys.argv:   # keep existing intro/hold frames, rebuild only the outro
    frames = [Image.open(os.path.join(OUT, f"l-{i:03d}.png")).convert("RGBA") for i in range(n_in + n_hold)]
else:
    frames = render_intro_and_hold()
frames += build_outro(frames[LAST_HOLD])

for f in os.listdir(OUT):
    if re.match(r"l-\d+\.png", f): os.remove(os.path.join(OUT, f))
total = 0
for i, fr in enumerate(frames):
    path = os.path.join(OUT, f"l-{i:03d}.png")
    if "--small" in sys.argv:   # ~5x smaller, slight banding on gradients
        fr = fr.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    fr.save(path, optimize=True); total += os.path.getsize(path)
print(f"{len(frames)} frames, {total/1e6:.2f} MB total; intro={n_in} hold={n_hold} outro={n_out}")
