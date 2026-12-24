#!/usr/bin/env python3
"""Prints the colour each painting stands on and the one along its top edge, for GroundTone.ground and .above (WirdCore).

A painted screen falls from this colour to the page, so it has to be the painting's own: the median
of the sand before the house, or of the majlis floor below the rug. Pulled down, it goes on above in the colour of
its sky or its ceiling. Run it after a painting changes:

    python3 -I scripts/sample_ground.py
"""
import os

import numpy as np
from PIL import Image

ASSETS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                      "App", "Resources", "Assets.xcassets", "Illustrations")
FRAMES = ["fajr", "dhuhr", "afternoon", "asr", "glow", "maghrib", "isha"]
BAND = {      # of the painting's height
    "ground": {"house": ("house", 0.94, 0.98), "majlis": ("majlis", 0.92, 0.96)},
    "above": {"house": ("house", 0, 0.03), "majlis": ("majlis-above", 0, 0.03)},
}

for end, bands in BAND.items():
    print(end)
    for painting, (picture, top, foot) in bands.items():
        for frame in FRAMES:
            folder = os.path.join(ASSETS, f"scene-{picture}-{frame}.imageset")
            source = next(f for f in os.listdir(folder) if not f.endswith(".json"))
            a = np.asarray(Image.open(os.path.join(folder, source)).convert("RGB")).astype(float)
            rows = a[int(a.shape[0] * top):int(a.shape[0] * foot)].reshape(-1, 3)
            r, g, b = (int(round(v)) for v in np.median(rows, axis=0))
            print(f"        case (.{painting}, .{frame}): return Tone(hex: 0x{r:02X}{g:02X}{b:02X})")
