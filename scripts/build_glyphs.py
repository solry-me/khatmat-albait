"""Builds the app's own glyphs (gpt v22) as template images: black silhouettes on white become a
solid shape on transparency, cropped square with SF Symbols-like padding. The app tints them like
SF Symbols (ink, or palm once a deed is done). See design/illustrations/gpt-brief-v22-deed-glyphs.md.

Run: ~/.venvs/cv/bin/python -I scripts/build_glyphs.py [preview.png]
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "design", "illustrations", "gpt", "v22")
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
NAMES = ["glyph-qiyam", "glyph-dua", "glyph-sadaqah"]
SIDE = 256


def build(name):
    img = Image.open(os.path.join(SRC, f"{name}.png")).convert("L")
    # Ink is dark: alpha from darkness, with a soft threshold so the edges stay smooth.
    a = np.asarray(img).astype(np.float32)
    alpha = np.clip((200 - a) / 120, 0, 1)
    m = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))
    bbox = m.point(lambda v: 255 if v > 40 else 0).getbbox()
    m = m.crop(bbox)
    w, h = m.size
    side = int(max(w, h) * 1.08)                 # a little air, as SF Symbols have
    sq = Image.new("L", (side, side), 0)
    sq.paste(m, ((side - w) // 2, (side - h) // 2))
    sq = sq.resize((SIDE, SIDE), Image.LANCZOS)
    out = Image.new("RGBA", (SIDE, SIDE), (0, 0, 0, 0))
    out.putalpha(sq)
    folder = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    out.save(os.path.join(folder, f"{name}.png"), optimize=True)
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": [{"idiom": "universal", "filename": f"{name}.png", "scale": "3x"}],
                   "info": {"author": "xcode", "version": 1},
                   "properties": {"template-rendering-intent": "template"}}, f, indent=2)
    return out


def main():
    outs = [build(n) for n in NAMES]
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (SIDE * len(outs) + 40, SIDE), (251, 244, 230))
        for i, o in enumerate(outs):
            tile = Image.new("RGB", (SIDE, SIDE), (251, 244, 230))
            ink = Image.new("RGB", (SIDE, SIDE), (20, 20, 20))
            tile.paste(ink, (0, 0), o)
            sheet.paste(tile, (i * (SIDE + 20), 0))
        sheet.save(sys.argv[1])
    print("built", ", ".join(NAMES))


if __name__ == "__main__":
    main()
