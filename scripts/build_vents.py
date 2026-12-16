"""Builds the house's unlit vents (design/GLASS.md, "the house lights up as you read").

At Isha the painting shows five clusters of lit vents, one above each part of the house. At night
Home lights them in turn as today's reading goes on (a fifth of the pages each), right to left as
Arabic reads. Each overlay here covers one cluster with the same wall unlit: the vents dark holes,
and the warm glow on the plaster taken off. They're full-size transparent PNGs aligned with the
painting, so they draw exactly where the painting is.

Run: ~/.venvs/cv/bin/python -I scripts/build_vents.py [preview.png]
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
SRC = os.path.join(ASSETS, "scene-house-isha.imageset", "scene-house-isha.jpg")


def clusters(warm):
    """Five groups of lit vent pixels, right to left."""
    ys, xs = np.nonzero(warm)
    pts = sorted(zip(xs, ys))
    groups = []
    for x, y in pts:
        for g in groups:
            if abs(g["cx"] - x) < 90 and abs(g["cy"] - y) < 90:
                g["xs"].append(x); g["ys"].append(y)
                g["cx"] = np.mean(g["xs"]); g["cy"] = np.mean(g["ys"])
                break
        else:
            groups.append({"xs": [x], "ys": [y], "cx": x, "cy": y})
    groups = [g for g in groups if len(g["xs"]) > 40]
    groups.sort(key=lambda g: -g["cx"])
    return groups


def main():
    img = Image.open(SRC).convert("RGB")
    a = np.asarray(img).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    warm = (r - b > 40) & (r > 110)
    groups = clusters(warm)
    assert len(groups) == 5, f"expected five vent clusters, found {len(groups)}"

    # The wall's own balance away from the vents, to take the glow's warmth back to it.
    wall = a[640:760, 430:520].reshape(-1, 3)
    wall_rb = float(np.median(wall[:, 0] - wall[:, 2]))
    wall_gb = float(np.median(wall[:, 1] - wall[:, 2]))

    # Unlit wall: remove warmth above the wall's own, and dim where the glow brightened it.
    excess = np.clip((r - b) - wall_rb, 0, None)
    unlit = a.copy()
    unlit[..., 0] = r - excess * 0.95
    unlit[..., 1] = g - np.clip((g - b) - wall_gb, 0, None) * 0.9
    unlit *= (1 - np.clip(excess / 255, 0, 0.35))[..., None]
    # The vent holes themselves: dark, as they are by day.
    holes = Image.fromarray((warm * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.2))
    hole = np.asarray(holes).astype(np.float32)[..., None] / 255
    dark = np.array([16, 20, 30], dtype=np.float32)
    unlit = unlit * (1 - hole) + dark * hole
    unlit = np.clip(unlit, 0, 255).astype(np.uint8)

    h, w = warm.shape
    previews = []
    for i, grp in enumerate(groups, start=1):
        # Only this cluster's vents: pixels near its middle (the door's warm wood can pass the
        # warmth test, and must not be unlit with them).
        mx, my = float(np.median(grp["xs"])), float(np.median(grp["ys"]))
        mine = np.zeros((h, w), dtype=np.uint8)
        for x, y in zip(grp["xs"], grp["ys"]):
            if abs(x - mx) < 45 and abs(y - my) < 45:
                mine[y, x] = 255
        # A soft glow around those vents: the overlay shows only there.
        # Wide enough to take the painted lamplight streaks on the plaster beside a cluster too,
        # but cut off just below its vents, so the door lintels under two clusters keep their
        # warm wood.
        spread = Image.fromarray(mine).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(30))
        glow = np.asarray(spread).astype(np.float32)
        glow = np.clip(glow / max(1.0, glow.max()) * 3.0, 0, 1)
        ymax = max(y for x, y in zip(grp["xs"], grp["ys"]) if abs(x - mx) < 45 and abs(y - my) < 45)
        ymin = min(y for x, y in zip(grp["xs"], grp["ys"]) if abs(x - mx) < 45 and abs(y - my) < 45)
        rows = np.arange(h)
        below = np.clip((ymax + 22 - rows) / 10, 0, 1)      # keeps the door lintels' wood
        above = np.clip((rows - (ymin - 32)) / 10, 0, 1)    # keeps the roof beams' pegs
        glow *= (below * above)[:, None]
        rgba = np.dstack([unlit, (glow * 255).astype(np.uint8)])
        rgba[glow <= 0.002] = 0          # empty where it doesn't show, so the PNG stays small
        out = Image.fromarray(rgba, "RGBA")
        name = f"vents-dark-{i}"
        folder = os.path.join(ASSETS, f"{name}.imageset")
        os.makedirs(folder, exist_ok=True)
        out.save(os.path.join(folder, f"{name}.png"), optimize=True)
        with open(os.path.join(folder, "Contents.json"), "w") as f:
            json.dump({"images": [{"idiom": "universal", "filename": f"{name}.png", "scale": "3x"}],
                       "info": {"author": "xcode", "version": 1}}, f, indent=2)
        previews.append(out)
        print(name, "centre %d,%d" % (mx, my))

    if len(sys.argv) > 1:
        # Preview: the house with 0..5 clusters lit, right to left.
        frames = []
        for lit in range(6):
            base = img.convert("RGBA")
            for k in range(lit, 5):
                base = Image.alpha_composite(base, previews[k])
            frames.append(base.crop((0, 560, 1024, 900)).convert("RGB"))
        sheet = Image.new("RGB", (1024, 340 * 6))
        for k, f in enumerate(frames):
            sheet.paste(f, (0, 340 * k))
        sheet.resize((512, 170 * 6)).save(sys.argv[1])


if __name__ == "__main__":
    main()
