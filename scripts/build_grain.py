#!/usr/bin/env python3
"""The brush strokes of the ground, for the app to lay over the colour that goes on under a painting (`GroundFall`): sand
for Home and the lane, the plastered floor for the majlis. Grey, half meaning no change, as wide as the paintings and as
large as in them, so nothing changes where one gives way to the other (owner, 25 Dec 2026: "these gradients don't match the
texture of the painting so the fade is a bit not smooth").

    ~/.venvs/cv/bin/python scripts/build_grain.py
"""
import os

import numpy as np
from PIL import Image

import build_illustrations as art

LUM = np.array([.299, .587, .114])
TALL = 0.72                                  # of its width: it has faded out by then


def bare(path, x0, y0, x1, y1):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32)[y0:y1, x0:x1].copy()


def grain(patch, width, seed, strength):
    dev = art.brushwork(patch, round(width * TALL), width, seed, ph=min(96, patch.shape[0] - 40)) @ LUM
    rel = dev / np.median(patch.reshape(-1, 3) @ LUM)
    rel -= rel.mean()
    return Image.fromarray(np.clip(127.5 + rel * 255 * strength, 0, 255).round().astype(np.uint8), "L")


sand = bare(os.path.join(art.GPT, "v37", "reference-day.png"), 620, 505, 1080, 560)
# Below the rug, past where the app's picture of the room ends: a small piece laid over and over came out as scales.
room = Image.open(os.path.join(art.GPT, "v38", "majlis-asr.png")).size[0] / 1024
floor = bare(os.path.join(art.GPT, "v38", "majlis-asr.png"), *(round(v * room) for v in (110, 880, 914, 1014)))
if room != 1:
    floor = np.asarray(Image.fromarray(floor.astype(np.uint8)).resize((804, 134), Image.LANCZOS)).astype(np.float32)
# As strong under the soft light the app lays it with as the strokes are in the paintings by night (measured).
for name, patch, width, seed, strength in (("sand", sand, 1210, 21, 1.6), ("floor", floor, 1024, 22, 1.0)):
    im = grain(patch, width, seed, strength)
    art.imageset(f"ground-{name}", im, fmt="jpg", quality=82)
    a = np.asarray(im).astype(float)
    print(name, im.size, "strength", round(a.std() / 127.5, 3))
