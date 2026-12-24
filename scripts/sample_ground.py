#!/usr/bin/env python3
"""Prints the colours each painting stands on and the one along its top edge, for GroundTone.ground and .above (WirdCore).

A painted screen falls from these colours to the page, so they have to be the painting's own: seven of them across the
sand before the house, the majlis floor just below the rug, the ground of the lane. One colour for the whole width made
a line where the lamplit floor is bright in the middle and dark at its sides (owner, 25 Dec 2026). Pulled down, a
painting goes on above in the colour of its sky or its ceiling. Run it after a painting changes:

    ~/.venvs/cv/bin/python -I scripts/sample_ground.py
"""
import os

import numpy as np
from PIL import Image

ASSETS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                      "App", "Resources", "Assets.xcassets", "Illustrations")
FRAMES = ["fajr", "dhuhr", "afternoon", "asr", "glow", "maghrib", "isha"]
# Where each picture melts into the page, of its height.
FEET = {"house": (0.90, 0.96), "majlis": (0.94, 0.97), "lane": (0.86, 0.93)}
ACROSS = 7


def painting(name):
    folder = os.path.join(ASSETS, f"scene-{name}.imageset")
    source = next(f for f in os.listdir(folder) if not f.endswith(".json"))
    return np.asarray(Image.open(os.path.join(folder, source)).convert("RGB")).astype(float)


def across(a, top, foot):
    """The light's own shape along the foot, without its stones and brush strokes."""
    row = np.median(a[int(a.shape[0] * top):int(a.shape[0] * foot)], axis=0)
    half = int(a.shape[1] * 0.08)
    window = np.hanning(2 * half + 3)[1:-1]
    row = np.pad(row, ((half, half), (0, 0)), mode="edge")
    row = np.stack([np.convolve(row[:, c], window / window.sum(), "valid") for c in range(3)], 1)
    return row[np.linspace(0, len(row) - 1, ACROSS).astype(int)]


def hexes(rows):
    return ", ".join("0x%02X%02X%02X" % tuple(int(round(v)) for v in row) for row in rows)


print("ground")
for name in ("house", "majlis"):
    for frame in FRAMES:
        print(f"        case (.{name}, .{frame}): return tones({hexes(across(painting(f'{name}-{frame}'), *FEET[name]))})")
for frame, dark in (("night", "true"), ("evening", "false")):
    print(f"        case (.lane, _) where frame.isDark == {dark}: return tones({hexes(across(painting(f'lane-{frame}'), *FEET['lane']))})")
print("above")
for name, picture in (("house", "house"), ("majlis", "majlis-above")):
    for frame in FRAMES:
        a = painting(f"{picture}-{frame}")
        print(f"        case (.{name}, .{frame}): return Tone(hex: {hexes([np.median(a[:int(a.shape[0] * 0.03)].reshape(-1, 3), axis=0)])})")
