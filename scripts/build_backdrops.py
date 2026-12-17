"""Builds the sky backdrops (design/GLASS.md): one clean vertical gradient per prayer, taken from that
prayer's house painting. Each row's colour is the painting's median colour across that row, so
the doors, vents and the sun drop out. The rows are then smoothed. The result runs from the sky
at the top through the horizon's glow to the light on the walls. The app stretches it over the
screen and cross-fades between neighbouring prayers.

v1 blurred the painting itself, and the doors and walls left blotchy smudges in the middle of the
screen; Hamza, 17 Dec 2026: "the blur effect looks so bad like that".

Those row gradients are the night washes. By day they went from the hour's colour to the cream page
and read as a cheap gradient, while the night ones (the colour of the hour falling to dark) felt
immersive (Hamza, 17 Dec 2026). So the day has its own washes (`backdrop-day-*`) built the way
light falls: luminous at the top where the sky is, a soft glow on the sun's side, and deeper,
richer colour of the same hour towards the bottom, never fading to cream. Cards float on them as
they do at night. The app lays a fine grain over them (`grain`, tiled) so they read as painted,
like the canvas of the paintings, and never band.

Run: ~/.venvs/cv/bin/python -I scripts/build_backdrops.py [night-preview.png [day-preview.png]]
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
FRAMES = ["fajr", "dhuhr", "asr", "maghrib", "isha"]
OUT_W, OUT_H = 4, 256          # one column is enough: the gradient is vertical


def gaussian(sigma):
    r = int(sigma * 3)
    x = np.arange(-r, r + 1)
    k = np.exp(-(x * x) / (2 * sigma * sigma))
    return k / k.sum()


def build(frame):
    src = os.path.join(ASSETS, f"scene-house-{frame}.imageset", f"scene-house-{frame}.jpg")
    a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    h, w, _ = a.shape
    rows = np.median(a, axis=1)                       # (h, 3): each row's typical colour
    # The bottom of the painting is the ground the house stands on; past the wall's foot the
    # gradient holds the wall's light rather than going to dark earth.
    foot = int(h * 0.80)
    rows[foot:] = rows[foot - 1]
    # Smooth down the screen: soft bands, no edges.
    k = gaussian(h * 0.08)
    pad = len(k) // 2
    padded = np.pad(rows, ((pad, pad), (0, 0)), mode="edge")
    smooth = np.stack([np.convolve(padded[:, c], k, mode="valid") for c in range(3)], axis=1)
    col = Image.fromarray(np.clip(smooth, 0, 255).astype(np.uint8)[:, None, :].repeat(OUT_W, axis=1))
    out = col.resize((OUT_W, OUT_H), Image.LANCZOS)
    folder = os.path.join(ASSETS, f"backdrop-{frame}.imageset")
    os.makedirs(folder, exist_ok=True)
    out.save(os.path.join(folder, f"backdrop-{frame}.png"), optimize=True)
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": [{"idiom": "universal", "filename": f"backdrop-{frame}.png"}],
                   "info": {"author": "xcode", "version": 1}}, f, indent=2)
    return out


# The day washes, top to bottom, and each hour's glow (x, y in 0-1 of the width/height, radius in
# widths, colour, strength). Hand-set from each painting's sky and walls; under Home's painting the
# wash is already the colour of its ground, so the painting melts into it.
DAY = {
    "fajr":    ([(0, 0xD9D5F1), (0.30, 0xC6BAE6), (0.62, 0xE4BFCB), (1, 0xC898AE)], (0.18, 0.10, 0.9, 0xFFF0F4, 0.45)),
    "dhuhr":   ([(0, 0xE4EEFB), (0.22, 0xCFE0F6), (0.40, 0xF2DCC0), (0.70, 0xE9B88E), (1, 0xDB9F7C)], (0.62, 0.04, 0.9, 0xFFFFFF, 0.50)),
    "asr":     ([(0, 0xF8DEB0), (0.35, 0xF3C489), (0.70, 0xE8A777), (1, 0xDB946C)], (0.85, 0.12, 0.9, 0xFFF3DC, 0.55)),
    "maghrib": ([(0, 0xEFCDC4), (0.35, 0xF1B590), (0.70, 0xE39C70), (1, 0xD08560)], (0.15, 0.20, 0.9, 0xFFE8CC, 0.50)),
    "isha":    ([(0, 0xD5DAE8), (0.35, 0xBFC6DC), (0.70, 0xA9AEC9), (1, 0x9299B8)], (0.80, 0.10, 0.9, 0xF4F6FF, 0.40)),
}
DAY_W, DAY_H = 96, 208           # smooth, so a small image stretches cleanly


def rgb(h):
    return np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255], np.float32)


def save(img, name, scale=None):
    folder = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    img.save(os.path.join(folder, f"{name}.png"), optimize=True)
    entry = {"idiom": "universal", "filename": f"{name}.png"}
    if scale:
        entry["scale"] = scale
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": [entry], "info": {"author": "xcode", "version": 1}}, f, indent=2)


def build_day(frame):
    stops, (gx, gy, gr, gc, ga) = DAY[frame]
    y = np.linspace(0, 1, DAY_H)
    col = np.stack([np.interp(y, [p for p, _ in stops], [rgb(c)[i] for _, c in stops]) for i in range(3)], axis=1)
    a = np.repeat(col[:, None, :], DAY_W, axis=1)
    yy, xx = np.mgrid[0:DAY_H, 0:DAY_W]
    d = np.sqrt(((xx / DAY_W) - gx) ** 2 + ((yy / DAY_W) - gy * DAY_H / DAY_W) ** 2) / gr
    m = (np.clip(1 - d, 0, 1) ** 2 * ga)[..., None]
    a = a * (1 - m) + rgb(gc) * m
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    save(img, f"backdrop-day-{frame}")
    return img


def build_grain():
    """A fine grain for the day washes: grey around the middle, laid over with an overlay blend,
    so it lightens and darkens evenly. 2x, so one grain is half a point."""
    rng = np.random.default_rng(7)
    n = np.clip(128 + rng.normal(0, 16, (192, 192)), 0, 255).astype(np.uint8)
    save(Image.fromarray(n, "L"), "grain", scale="2x")


def main():
    days = [build_day(f) for f in FRAMES]
    build_grain()
    if len(sys.argv) > 2:
        sheet = Image.new("RGB", (180 * len(FRAMES), 390))
        for i, t in enumerate(days):
            sheet.paste(t.resize((180, 390), Image.BICUBIC), (i * 180, 0))
        sheet.save(sys.argv[2])
    tiles = [build(f) for f in FRAMES]
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (180 * len(FRAMES), 390))
        for i, t in enumerate(tiles):
            sheet.paste(t.resize((180, 390), Image.BILINEAR), (i * 180, 0))
        sheet.save(sys.argv[1])
    print("built", ", ".join(f"backdrop-{f}, backdrop-day-{f}" for f in FRAMES), "and grain")


if __name__ == "__main__":
    main()
