"""Builds the sky backdrops (design/GLASS.md): one clean vertical gradient per prayer, taken from that
prayer's house painting. Each row's colour is the painting's median colour across that row, so
the doors, vents and the sun drop out. The rows are then smoothed. The result runs from the sky
at the top through the horizon's glow to the light on the walls. The app stretches it over the
screen and cross-fades between neighbouring prayers.

v1 blurred the painting itself, and the doors and walls left blotchy smudges in the middle of the
screen; Hamza, 17 Dec 2026: "the blur effect looks so bad like that".

Run: ~/.venvs/cv/bin/python -I scripts/build_backdrops.py [preview.png]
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


def main():
    tiles = [build(f) for f in FRAMES]
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (180 * len(FRAMES), 390))
        for i, t in enumerate(tiles):
            sheet.paste(t.resize((180, 390), Image.BILINEAR), (i * 180, 0))
        sheet.save(sys.argv[1])
    print("built", ", ".join(f"backdrop-{f}" for f in FRAMES))


if __name__ == "__main__":
    main()
