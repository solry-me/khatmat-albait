#!/usr/bin/env python3
"""Turns the generated illustrations in design/illustrations/raw into asset-catalog imagesets.

The raw images were generated with FLUX.1 [schnell] on Cloudflare Workers AI (Apache-2.0 model,
outputs usable commercially). Run: python3 -I scripts/build_illustrations.py
"""
import json, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "design", "illustrations", "raw")
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")

def imageset(name, img, fmt="png", quality=86):
    d = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    fn = f"{name}.{ 'jpg' if fmt == 'jpg' else 'png'}"
    path = os.path.join(d, fn)
    if fmt == "jpg":
        img.convert("RGB").save(path, "JPEG", quality=quality, optimize=True, progressive=True)
    else:
        img.save(path, "PNG", optimize=True)
    json.dump({"images": [{"idiom": "universal", "filename": fn, "scale": "3x"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)

def load(n):
    return Image.open(os.path.join(RAW, n + ".png")).convert("RGB")

def bg_mask(img, tol=28):
    """Pixels that differ from the corner (background) colour."""
    px = img.load(); w, h = img.size
    corners = [px[2, 2], px[w - 3, 2], px[2, h - 3], px[w - 3, h - 3]]
    bg = tuple(sum(c[i] for c in corners) // 4 for i in range(3))
    m = Image.new("L", img.size, 0); mp = m.load()
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            if abs(p[0] - bg[0]) + abs(p[1] - bg[1]) + abs(p[2] - bg[2]) > tol:
                mp[x, y] = 255
    return m

def avatar(name, size=216):
    img = load(name)
    small = img.resize((256, 256))
    m = bg_mask(small)
    x0, y0, x1, y1 = m.getbbox()
    s = 1024 / 256
    width = (x1 - x0) * s
    cx = (x0 + x1) / 2 * s
    cy = y0 * s + width / 2              # disc top + radius (figures may hang below the disc)
    r = width / 2 * 0.985
    crop = img.crop((int(cx - r), int(cy - r), int(cx + r), int(cy + r))).resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    out = crop.convert("RGBA"); out.putalpha(mask.resize((size, size), Image.LANCZOS))
    imageset(name, out)

def window(name, size=240):
    img = load(name)
    m = bg_mask(img, tol=40).filter(ImageFilter.MaxFilter(3))
    bbox = m.getbbox()
    out = img.convert("RGBA"); out.putalpha(m)
    out = out.crop(bbox)
    w, h = out.size
    sc = size / max(w, h)
    out = out.resize((max(1, int(w * sc)), max(1, int(h * sc))), Image.LANCZOS)
    imageset("window", out)

def square(name, size, src=None, fmt="jpg", crop=None):
    img = load(src or name)
    if crop: img = img.crop(crop)
    imageset(name, img.resize((size, size), Image.LANCZOS), fmt=fmt)

def main():
    os.makedirs(ASSETS, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}},
              open(os.path.join(ASSETS, "Contents.json"), "w"), indent=2)
    for a in ["avatar-baba", "avatar-mama", "avatar-son", "avatar-daughter", "avatar-jadd", "avatar-jaddah"]:
        avatar(a)
    window("window-lit-a")
    for s in ["sky-fajr", "sky-dhuhr", "sky-asr", "sky-maghrib", "sky-isha"]:
        square(s, 180, crop=(80, 80, 944, 944))
    square("door-closed", 1024, src="door-closed-a")
    square("door-open", 1024, src="door-open-b")
    square("house-roof", 1024)
    for s in ["scene-family", "scene-rehal", "scene-lastten", "scene-reminder", "scene-eid", "scene-town", "scene-night-lantern"]:
        square(s.replace("-lantern", ""), 900, src=s)
    print("done:", sorted(os.listdir(ASSETS)))

main()
