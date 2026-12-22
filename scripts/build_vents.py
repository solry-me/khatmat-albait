"""Builds the house's unlit vents (design/GLASS.md, "the house lights up as you read").

At Isha the painting shows five clusters of lit vents, one above each part of the house. At night
Home lights them in turn as today's reading goes on (a fifth of the pages each), right to left as
Arabic reads. Each overlay here covers one cluster with the same wall unlit. They're full-size
transparent PNGs aligned with the painting, so they draw exactly where the painting is.

The unlit wall is not the lit one with its glow subtracted: that left a dirty halo round every
cluster and orange stains on the big tower (seen 23 Dec 2026). It's the dawn painting's own dark
vents and plaster, moved onto the night's vents and brought to the night wall's colour.

The night painting itself also had two orange streaks under the big tower's outer pegs, with no
lamp to cast them. `--clean` takes them off the two Isha frames (once; it's harmless to repeat).

Run: ~/.venvs/cv/bin/python -I scripts/build_vents.py [--clean] [preview.png]
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")


PEGS = [(235, 562), (306, 562), (381, 562)]            # the big tower's roof pegs


def frame(name):
    return os.path.join(ASSETS, f"scene-house-{name}.imageset", f"scene-house-{name}.jpg")


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32)


def blur(a, sigma):
    """Gaussian blur of a float map (PIL blurs only 8-bit)."""
    r = int(sigma * 3)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    for axis in (0, 1):
        pad = [(0, 0)] * a.ndim
        pad[axis] = (r, r)
        p = np.pad(a, pad, mode="edge")
        a = np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), axis, p)
    return a


def clusters(night):
    """The five groups of lit vents, right to left: (middle x, middle y, their pixels)."""
    r, b = night[..., 0], night[..., 2]
    warm = (r - b > 40) & (r > 110)
    groups = []
    for y, x in sorted(zip(*np.nonzero(warm)), key=lambda p: p[1]):
        for g in groups:
            if abs(np.mean(g[0]) - x) < 90 and abs(np.mean(g[1]) - y) < 90:
                g[0].append(x); g[1].append(y)
                break
        else:
            groups.append(([x], [y]))
    out = []
    for xs, ys in groups:
        if len(xs) <= 40:
            continue
        mx, my = float(np.median(xs)), float(np.median(ys))
        near = [(x, y) for x, y in zip(xs, ys) if abs(x - mx) < 45 and abs(y - my) < 45]
        x0, x1 = min(p[0] for p in near), max(p[0] for p in near)
        y0, y1 = min(p[1] for p in near), max(p[1] for p in near)
        out.append(((x0 + x1) / 2, (y0 + y1) / 2, near))
    out.sort(key=lambda c: -c[0])
    return out


# How far the dawn painting's vents sit from the night's, read off their pale sills (right to left).
DAWN_SHIFT = [(-1, 1), (0, 1), (-1, 1), (-1, 1), (1, 1)]


def unlit_wall(night, dawn, cx, cy, shift, clear):
    """The dawn's plaster in the night's colour, near one cluster. `clear` is True where the night
    painting's wall is neither lit nor wood nor hole, so its colour can be trusted."""
    moved = np.roll(dawn, (shift[1], shift[0]), axis=(0, 1))
    y0, y1 = max(0, int(cy) - 170), min(1024, int(cy) + 170)
    x0, x1 = max(0, int(cx) - 170), min(1024, int(cx) + 170)
    n, d = night[y0:y1, x0:x1], moved[y0:y1, x0:x1]
    wood = (d[..., 0] - d[..., 2] > 20) | (d.mean(axis=2) < 110)      # pegs, doors, holes at dawn
    ok = (clear[y0:y1, x0:x1] & ~wood).astype(np.float32)
    w = blur(ok, 26) + 1e-4
    ratio = (blur(n * ok[..., None], 26) / w[..., None]) / np.maximum(blur(d * ok[..., None], 26) / w[..., None], 1)
    out = night.copy()
    out[y0:y1, x0:x1] = np.clip(d * ratio, 0, 255)
    return out


def soft_box(cx, cy, left, right, up, down, soft):
    ys, xs = np.mgrid[0:1024, 0:1024].astype(np.float32)
    dx = np.minimum(xs - (cx - left), (cx + right) - xs)
    dy = np.minimum(ys - (cy - up), (cy + down) - ys)
    t = np.clip(np.minimum(dx, dy) / soft, 0, 1)
    return t * t * (3 - 2 * t)


def main():
    args = [a for a in sys.argv[1:] if a != "--clean"]
    night, dawn = load(frame("isha")), load(frame("fajr"))
    groups = clusters(night)
    assert len(groups) == 5, f"expected five vent clusters, found {len(groups)}"
    # Trustworthy night wall: no warmth beyond the wall's own, and away from every cluster.
    rb = blur(night[..., 0] - night[..., 2], 3)
    clear = rb < np.median(rb[640:760, 430:520]) + 2
    for cx, cy, _ in groups:
        clear[int(cy) - 60:int(cy) + 60, max(0, int(cx) - 80):int(cx) + 80] = False

    if "--clean" in sys.argv:
        cx, cy, _ = groups[3]                              # the big tower's
        wall = unlit_wall(night, dawn, cx, cy, DAWN_SHIFT[3], clear)
        around = soft_box(cx, cy, 96, 96, 78, 27, 8)       # from the string course to the lintel
        keep = soft_box(cx, cy, 42, 42, 42, 60, 14)        # the vents and their own glow stay
        ys, xs = np.mgrid[0:1024, 0:1024]
        for px, py in PEGS:                                # and so do the three pegs
            keep = np.maximum(keep, np.clip((19 - np.hypot(xs - px, ys - py)) / 4, 0, 1))
        m = (around * (1 - keep))[..., None]
        for name in ("isha", "isha-open"):
            f = load(frame(name))
            Image.fromarray(np.clip(f * (1 - m) + wall * m, 0, 255).round().astype(np.uint8)).save(
                frame(name), quality=93, subsampling=0)
        night = load(frame("isha"))

    overlays = []
    for i, (cx, cy, near) in enumerate(groups, start=1):
        wall = unlit_wall(night, dawn, cx, cy, DAWN_SHIFT[i - 1], clear)
        up = cy - min(p[1] for p in near)
        down = max(p[1] for p in near) - cy
        # Out past the glow, but short of the pegs above and the lintels below two clusters.
        mask = soft_box(cx, cy, 66, 66, up + (22 if i in (2, 4) else 36), down + (14 if i in (2, 4) else 30), 12)
        alpha = (mask * 255).round().astype(np.uint8)
        rgba = np.dstack([wall.round().astype(np.uint8), alpha])
        rgba[alpha == 0] = 0                               # empty where it doesn't show: a small file
        out = Image.fromarray(rgba, "RGBA")
        name = f"vents-dark-{i}"
        folder = os.path.join(ASSETS, f"{name}.imageset")
        os.makedirs(folder, exist_ok=True)
        out.save(os.path.join(folder, f"{name}.png"), optimize=True)
        with open(os.path.join(folder, "Contents.json"), "w") as f:
            json.dump({"images": [{"idiom": "universal", "filename": f"{name}.png", "scale": "3x"}],
                       "info": {"author": "xcode", "version": 1}}, f, indent=2)
        overlays.append(out)
        print(name, "centre %d,%d" % (cx, cy))

    if args:
        # Preview: the house with 0, 2 and 5 clusters lit, right to left.
        sheet = Image.new("RGB", (1024, 340 * 3))
        for k, lit in enumerate((0, 2, 5)):
            base = Image.open(frame("isha")).convert("RGBA")
            for o in overlays[lit:]:
                base = Image.alpha_composite(base, o)
            sheet.paste(base.convert("RGB").crop((0, 540, 1024, 880)), (0, 340 * k))
        sheet.save(args[0])


if __name__ == "__main__":
    main()
