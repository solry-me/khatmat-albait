"""Builds the sky backdrops (design/GLASS.md): each prayer's house painting, cropped the way a tall
screen sees it, blurred into a soft wash of its light and saved small. The app stretches them to
the full screen and cross-fades between neighbouring prayers. Blurring here means none happens on
the phone.

Run: ~/.venvs/cv/bin/python -I scripts/build_backdrops.py
"""
import json
import os
import sys

from PIL import Image, ImageFilter, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
FRAMES = ["fajr", "dhuhr", "asr", "maghrib", "isha"]
# The screen's shape (iPhone 6.1-6.3"), and the backdrop's size in pixels: small, since it is all
# blur; the phone scales it up smoothly.
ASPECT = 402 / 874
OUT_W, OUT_H = 60, 130


def build(frame):
    src = os.path.join(ASSETS, f"scene-house-{frame}.imageset", f"scene-house-{frame}.jpg")
    img = Image.open(src).convert("RGB")
    w, h = img.size
    # SkyPainting fills a tall frame with the square painting by its height, bottom-aligned and
    # centred: the screen sees the middle strip. Take a narrower strip, a little right of centre,
    # so the doors either side don't smear into dark patches.
    cw = int(h * ASPECT * 0.55)
    x0 = (w - cw) // 2 + int(w * 0.04)
    strip = img.crop((x0, 0, x0 + cw, h))
    # Blur at a working size, then shrink: a wash of the sky over the wall's colour.
    work = strip.resize((cw // 6, h // 6), Image.LANCZOS)
    work = work.filter(ImageFilter.GaussianBlur(radius=work.width * 0.09))
    work = ImageEnhance.Color(work).enhance(1.08)
    out = work.resize((OUT_W, OUT_H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(radius=1.2))
    folder = os.path.join(ASSETS, f"backdrop-{frame}.imageset")
    os.makedirs(folder, exist_ok=True)
    out.save(os.path.join(folder, f"backdrop-{frame}.png"), optimize=True)
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": [{"idiom": "universal", "filename": f"backdrop-{frame}.png"}],
                   "info": {"author": "xcode", "version": 1}}, f, indent=2)
    return out


def main():
    sheet = Image.new("RGB", (OUT_W * len(FRAMES) * 3, OUT_H * 3))
    for i, frame in enumerate(FRAMES):
        out = build(frame)
        sheet.paste(out.resize((OUT_W * 3, OUT_H * 3), Image.BILINEAR), (i * OUT_W * 3, 0))
    if len(sys.argv) > 1:
        sheet.save(sys.argv[1])
    print("built", ", ".join(f"backdrop-{f}" for f in FRAMES))


if __name__ == "__main__":
    main()
