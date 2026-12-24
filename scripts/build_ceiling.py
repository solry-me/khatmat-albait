#!/usr/bin/env python3
"""More of the majlis ceiling, above the painting's top edge, for when the family page is pulled down.

The page used to enlarge the whole painting instead (owner, 24 Dec 2026: "makes the illustrations look bad,
instead make the sky extend past a little bit"). A mirrored ceiling would bend every beam at the join, so each
point is taken from further down its own line towards the place the beams meet: they run on straight, and widen
as they come nearer. Run it again after the majlis paintings change.

    python3 -I scripts/build_ceiling.py
"""
import glob
import json
import pathlib

import numpy as np
from PIL import Image

ART = pathlib.Path(__file__).resolve().parent.parent / "App/Resources/Assets.xcassets/Illustrations"
MEET = (512, 467)      # where everything that runs away from us meets (build_village.EYE), in the painting's own pixels
TALL = 713             # 280 points on a screen 402 wide
REACH = 0.53           # how quickly it goes down the ceiling that was painted: all of it stays above the wall


def ceiling(painting):
    src = np.asarray(painting.convert("RGB")).astype(float)
    h, w, _ = src.shape
    y, x = np.mgrid[-TALL:0, 0:w].astype(float)
    far = (MEET[1] - y) / MEET[1]
    k = far ** -REACH / far
    sx = np.clip(MEET[0] + (x - MEET[0]) * k, 0, w - 1.001)
    sy = np.clip(MEET[1] + (y - MEET[1]) * k, 0, h - 1.001)
    x0, y0 = sx.astype(int), sy.astype(int)
    fx, fy = (sx - x0)[..., None], (sy - y0)[..., None]
    top = src[y0, x0] * (1 - fx) + src[y0, x0 + 1] * fx
    low = src[y0 + 1, x0] * (1 - fx) + src[y0 + 1, x0 + 1] * fx
    return Image.fromarray(np.clip(top * (1 - fy) + low * fy + 0.5, 0, 255).astype("uint8"))


for folder in sorted(glob.glob(str(ART / "scene-majlis-*.imageset"))):
    folder = pathlib.Path(folder)
    if folder.stem.startswith("scene-majlis-above"):
        continue
    frame = folder.stem.removeprefix("scene-majlis-")
    name = f"scene-majlis-above-{frame}"
    out = ART / f"{name}.imageset"
    out.mkdir(exist_ok=True)
    painting = next(p for p in folder.iterdir() if p.suffix in (".jpg", ".png", ".heic"))
    ceiling(Image.open(painting)).save(out / f"{name}.jpg", quality=84)
    contents = json.loads((folder / "Contents.json").read_text())
    for image in contents["images"]:
        if "filename" in image:
            image["filename"] = f"{name}.jpg"
    (out / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
    print(name, (out / f"{name}.jpg").stat().st_size // 1024, "KB")
