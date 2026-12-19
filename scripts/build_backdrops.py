"""Builds the sky backdrops (design/GLASS.md): one clean vertical gradient per prayer, taken from that
prayer's house painting. Each row's colour is the painting's median colour across that row, so
the doors, vents and the sun drop out. The rows are then smoothed. The result runs from the sky
at the top through the horizon's glow to the light on the walls. The app stretches it over the
screen and cross-fades between neighbouring prayers.

v1 blurred the painting itself, and the doors and walls left blotchy smudges in the middle of the
screen; the owner, 17 Dec 2026: "the blur effect looks so bad like that".

Those row gradients are the night washes. By day they went from the hour's colour to the cream page
and read as a cheap gradient, while the night ones (the colour of the hour falling to dark) felt
immersive (owner, 17 Dec 2026). So the day has its own washes (`backdrop-day-*`) built the way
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


# The day washes. The light has a direction: each hour has the colours down its sun side and
# down its far side (sampled from the painting's sky and walls), and a broad glow where the sun is.
# The far foot cools to dusty rose, so the cream cards and the gold button stand off it, as the
# night washes fall to dark (Codex review r35: "give the light a direction and a shadow colour").
# Under Home's painting the wash is already the colour of its ground, so the painting melts in.
DAY = {
    # frame: (sun side, stops down the sun side, stops down the far side, glow (x, y, r, colour, a))
    "fajr":    ("left", [(0, 0xDCD8F2), (0.30, 0xC9BEE8), (0.62, 0xE9C4CD), (1, 0xD3A5B3)],
                        [(0, 0xD5D1EF), (0.30, 0xC1B5E3), (0.62, 0xDDB7C8), (1, 0xB993AB)], (0.15, 0.10, 1.0, 0xFFF0F4, 0.45)),
    "dhuhr":   ("left", [(0, 0xE6F0FC), (0.22, 0xD2E2F7), (0.42, 0xF3DCBF), (0.75, 0xEBB990), (1, 0xE2A883)],
                        [(0, 0xE1ECFB), (0.22, 0xCCDDF5), (0.42, 0xEDD3BC), (0.75, 0xDDAC93), (1, 0xCB9A8C)], (0.40, 0.04, 1.0, 0xFFFFFF, 0.50)),
    "asr":     ("left", [(0, 0xF6D9A8), (0.40, 0xF0BC86), (0.75, 0xE6A479), (1, 0xDA9476)],
                        [(0, 0xF4D2A2), (0.40, 0xEDB283), (0.75, 0xDB9578), (1, 0xC98778)], (0.10, 0.08, 1.0, 0xFFE6AE, 0.55)),
    "maghrib": ("left", [(0, 0xF0D0C6), (0.35, 0xF2B992), (0.70, 0xE6A177), (1, 0xD98E67)],
                        [(0, 0xECC8C2), (0.35, 0xEBAD90), (0.70, 0xD69275), (1, 0xC07D6B)], (0.12, 0.18, 1.0, 0xFFE8CC, 0.50)),
    "isha":    ("right", [(0, 0xD7DCEA), (0.35, 0xC2C9DE), (0.70, 0xADB2CC), (1, 0x979EBC)],
                         [(0, 0xD2D7E6), (0.35, 0xBAC1D8), (0.70, 0xA2A8C4), (1, 0x8A91B0)], (0.80, 0.10, 1.0, 0xF4F6FF, 0.40)),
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
    side, sun_stops, far_stops, (gx, gy, gr, gc, ga) = DAY[frame]
    y = np.linspace(0, 1, DAY_H)
    ramp = lambda stops: np.stack([np.interp(y, [p for p, _ in stops], [rgb(c)[i] for _, c in stops]) for i in range(3)], axis=1)
    sun, far = ramp(sun_stops), ramp(far_stops)                 # (h, 3) each
    x = np.linspace(0, 1, DAY_W)
    w = x if side == "left" else 1 - x                          # 0 on the sun side, 1 on the far side
    w = w * w * (3 - 2 * w)                                     # smoothstep
    a = sun[:, None, :] * (1 - w[None, :, None]) + far[:, None, :] * w[None, :, None]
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
