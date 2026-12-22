"""Builds the two in-between hours of the house and its majlis (design/GLASS.md).

The app cross-fades the paintings between prayers. Fading Asr's orange straight into Maghrib's
purple passes through grey-brown, and Dhuhr's blue into Asr's orange through a dull beige: Home was
muddy for the last hour before Maghrib, the time most people open it. So each of those fades goes by
way of one more frame:

- `glow` (halfway from Asr to Maghrib): the colour's hue turns from orange through coral to crimson
  with its richness kept (OKLCh), as a real sunset does;
- `afternoon` (halfway from Dhuhr to Asr): the horizon warms first, under a sky still blue.

Every picture that has one frame per prayer gets both: the house (door shut and open), the majlis,
and the screen washes. Run it again after any of those paintings change, then
scripts/build_widget_assets.py:

    ~/.venvs/cv/bin/python -I scripts/build_sky_between.py
"""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")

M1 = np.array([[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566],
               [.0883024619, .2817188376, .6299787005]])
M2 = np.array([[.2104542553, .7936177850, -.0040720468], [1.9779984951, -2.4285922050, .4505937099],
               [.0259040371, .7827717662, -.8086757660]])


def to_lab(rgb):
    linear = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)
    return np.cbrt(linear @ M1.T) @ M2.T


def to_rgb(lab):
    linear = np.clip(((lab @ np.linalg.inv(M2).T) ** 3) @ np.linalg.inv(M1).T, 0, 1)
    return np.where(linear <= .0031308, linear * 12.92, 1.055 * linear ** (1 / 2.4) - .055)


def turn(a, b, t=0.5):
    """Halfway between two pictures with the hue going round the short way and its richness kept."""
    a, b = to_lab(a), to_lab(b)
    chroma_a, chroma_b = np.hypot(a[..., 1], a[..., 2]), np.hypot(b[..., 1], b[..., 2])
    hue_a, hue_b = np.arctan2(a[..., 2], a[..., 1]), np.arctan2(b[..., 2], b[..., 1])
    hue = hue_a + ((hue_b - hue_a + np.pi) % (2 * np.pi) - np.pi) * t
    chroma = chroma_a * (1 - t) + chroma_b * t
    light = a[..., 0] * (1 - t) + b[..., 0] * t
    return to_rgb(np.stack([light, chroma * np.cos(hue), chroma * np.sin(hue)], -1))


def warm_from_below(a, b, horizon=0.52):
    """Dhuhr to Asr: blue overhead, gold at the horizon, and everything below it halfway."""
    y = np.linspace(0, 1, a.shape[0])[:, None, None]
    s = np.clip((y - 0.02) / (horizon - 0.02), 0, 1)
    t = np.where(y < horizon, 0.12 + 0.68 * s * s * (3 - 2 * s), 0.5 + 0.3 * np.clip(1 - (y - horizon) / 0.12, 0, 1))
    return a * (1 - t) + b * t


def half(a, b):
    return (a + b) / 2


def glow_wash(a, b):
    """The night wash under the glow. Its foot is the walls' orange, which the app darkens to
    night: that was brown again. It falls through wine instead, below where the house stands."""
    out = turn(a, b)
    y = np.linspace(0, 1, out.shape[0])[:, None, None]
    s = np.clip((y - 0.44) / 0.34, 0, 1)
    wine = np.array([0x9A, 0x3C, 0x5E]) / 255
    return out * (1 - 0.85 * s * s * (3 - 2 * s)) + wine * 0.85 * s * s * (3 - 2 * s)


def source(name):
    folder = os.path.join(ASSETS, f"{name}.imageset")
    return os.path.join(folder, next(f for f in os.listdir(folder) if not f.endswith(".json")))


def load(name):
    return np.asarray(Image.open(source(name)).convert("RGB")).astype(np.float64) / 255


def build(pattern, a, b, out, how):
    first = pattern.format(a)
    picture = Image.fromarray((np.clip(how(load(first), load(pattern.format(b))), 0, 1) * 255 + 0.5).astype(np.uint8))
    name = pattern.format(out)
    folder = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    extension = os.path.splitext(source(first))[1]
    path = os.path.join(folder, name + extension)
    if extension == ".png":
        picture.save(path, optimize=True)
    else:
        picture.save(path, quality=88, optimize=True, progressive=True)
    with open(os.path.join(ASSETS, f"{first}.imageset", "Contents.json")) as f:
        contents = json.load(f)
    contents["images"][0]["filename"] = name + extension
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)
        f.write("\n")
    print(f"{name}: {os.path.getsize(path) // 1024} KB")


def main():
    for door in ("", "-open"):
        build("scene-house-{}" + door, "asr", "maghrib", "glow", turn)
        build("scene-house-{}" + door, "dhuhr", "asr", "afternoon", warm_from_below)
    build("scene-majlis-{}", "asr", "maghrib", "glow", turn)
    build("scene-majlis-{}", "dhuhr", "asr", "afternoon", half)
    build("backdrop-{}", "asr", "maghrib", "glow", glow_wash)
    build("backdrop-day-{}", "asr", "maghrib", "glow", turn)
    for wash in ("backdrop-{}", "backdrop-day-{}"):
        build(wash, "dhuhr", "asr", "afternoon", half)


if __name__ == "__main__":
    main()
