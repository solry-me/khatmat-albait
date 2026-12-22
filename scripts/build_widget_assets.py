#!/usr/bin/env python3
"""Small copies of the house's art for the widget extension.

A widget has about 30 MB of memory and iOS refuses large images in it, so Extensions/Widgets has its
own catalog with the same names as the app's, sized for the largest place they're drawn (a 170 pt
square, 510 px). Run again after the house, its vents or the sun and moon change:

    python3 -I scripts/build_widget_assets.py
"""
import json
import os
import shutil

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
OUT = os.path.join(ROOT, "Extensions", "Widgets", "Assets.xcassets")
SIDE = 540

FRAMES = ["fajr", "dhuhr", "afternoon", "asr", "glow", "maghrib", "isha"]
NAMES = ([f"scene-house-{f}{o}" for f in FRAMES for o in ("", "-open")]
         + [f"vents-dark-{i}" for i in range(1, 6)]
         + ["scene-house-sky", "sprite-sun", "sprite-moon"])


def write(path, value):
    with open(path, "w") as f:
        json.dump(value, f, indent=2)
        f.write("\n")


def main():
    shutil.rmtree(OUT, ignore_errors=True)
    os.makedirs(OUT)
    info = {"author": "xcode", "version": 1}
    write(os.path.join(OUT, "Contents.json"), {"info": info})
    total = 0
    for name in NAMES:
        folder = os.path.join(SRC, f"{name}.imageset")
        source = next(f for f in os.listdir(folder) if not f.endswith(".json"))
        image = Image.open(os.path.join(folder, source))
        if max(image.size) > SIDE:
            image = image.resize((SIDE, SIDE), Image.LANCZOS)
        out = os.path.join(OUT, f"{name}.imageset")
        os.makedirs(out)
        path = os.path.join(out, source)
        if source.endswith(".png"):
            image.save(path, optimize=True)
        else:
            image.convert("RGB").save(path, quality=88, optimize=True)
        total += os.path.getsize(path)
        write(os.path.join(out, "Contents.json"),
              {"images": [{"idiom": "universal", "filename": source, "scale": "3x"}], "info": info})
    print(f"{len(NAMES)} images, {total // 1024} KB")


if __name__ == "__main__":
    main()
