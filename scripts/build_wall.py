#!/usr/bin/env python3
"""The lock's wall: the front wall of Home's house with someone's apps in its little windows, at every hour of the day,
once behind frosted glass and once open (`App/Lock/LockScene.swift`).

One painting (gpt/v39/wall.png, made from Home's own on 26 Dec 2026: "the theme is inconsistent with our app"). The other
hours are Home's: how each of its colours changes from the afternoon to that hour is learnt from its seven paintings and
laid on this one, its sky and the sand at its foot are taken from them row by row, and the brushwork stays the wall's own.
The tiles are lit as the wall is; at night, open, each has its lamp.

    python3 -I scripts/build_wall.py        (after build_village.py and build_sky_between.py; about 20 seconds)
"""
import json
import os

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOME = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
OUT = os.path.join(ROOT, "App", "Lock", "LockArt.xcassets")
WALL = os.path.join(ROOT, "design", "illustrations", "gpt", "v39", "wall.png")
FRAMES = ["fajr", "dhuhr", "afternoon", "asr", "glow", "maghrib", "isha"]
N = 1206                     # the width of a Pro, in its own pixels
FOOT = 0.92                  # where the wall stands on the sand (`LockScene.foot`)
# The windows, in thousandths of the picture: their columns and their rows, frames included.
COLUMNS = [(30, 156), (171, 296), (701, 828), (843, 970)]
ROWS = [(395, 527), (544, 678), (698, 832)]
LAMP = {"fajr": 0.62, "maghrib": 0.55, "glow": 0.22, "isha": 0.9}        # how much of its light a tile has from its own lamp
WARM = np.array([1.0, 0.84, 0.60], np.float32)


def load(path):
    return np.asarray(Image.open(path).convert("RGB").resize((N, N), Image.LANCZOS)).astype(np.float32) / 255


def image(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def soft(a, r):
    return np.asarray(image(a).filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255


def tone(a, x0, y0, x1, y1):
    """The colour of a piece, given in thousandths."""
    k = N / 1000
    return np.median(a[int(y0 * k):int(y1 * k), int(x0 * k):int(x1 * k)].reshape(-1, 3), axis=0)


def terms(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return np.stack([np.ones_like(r), r, g, b, r * r, g * g, b * b, r * g, g * b, r * b], -1)


def in_homes_afternoon(wall, home):
    """The smallest change that carries this wall's sky, plaster, frames and sand onto Home's."""
    plaster = tone(home, 790, 640, 872, 780)
    mine = np.array([tone(wall, 50, 50, 950, 220), tone(wall, 420, 400, 600, 800), tone(wall, 34, 450, 42, 500),
                     tone(wall, 100, 950, 900, 990), tone(wall, 520, 300, 560, 360)])
    theirs = np.array([tone(home, 100, 80, 900, 270), plaster, tone(home, 537, 600, 550, 760),
                       tone(home, 300, 880, 900, 980), plaster])
    x = np.c_[mine, np.ones(5)]
    m = np.linalg.solve(x.T @ x + 0.03 * np.eye(4), x.T @ (theirs - mine))
    return np.clip(wall + np.concatenate([wall, np.ones((N, N, 1), np.float32)], 2) @ m, 0, 1)


def sky_of(wall):
    """1 over the merlons, 0 from them down."""
    near = np.abs(soft(wall, 2) - tone(wall, 50, 50, 950, 200)).max(-1) < 0.075
    sky = np.zeros((N, N), np.float32)
    for x in range(N):
        ends = np.where(~near[:, x])[0]
        ends = ends[ends > int(0.23 * N)]
        sky[:(ends[0] + 4 if len(ends) else 0), x] = 1       # over their edge, which has the old sky in it
    return soft(np.repeat(sky[..., None], 3, 2), 1.2)[..., :1]


def windows(inset):
    a, k = np.zeros((N, N, 3), np.float32), N / 1000
    for x0, x1 in COLUMNS:
        for y0, y1 in ROWS:
            a[int((y0 + inset) * k):int((y1 - inset) * k), int((x0 + inset) * k):int((x1 - inset) * k)] = 1
    return a


def save(name, a, quality):
    d = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    image(a).save(os.path.join(d, f"{name}.jpg"), "JPEG", quality=quality, optimize=True, progressive=True)
    json.dump({"images": [{"idiom": "universal", "filename": f"{name}.jpg", "scale": "3x"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)


def main():
    os.makedirs(OUT, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(OUT, "Contents.json"), "w"), indent=2)
    home = {f: load(os.path.join(HOME, f"scene-house-{f}.imageset", f"scene-house-{f}.jpg")) for f in FRAMES}
    wall = in_homes_afternoon(load(WALL), home["asr"])
    flat = soft(wall, 14)
    strokes, sky = wall - flat, sky_of(wall)
    tile, frame = soft(windows(15), 2.5)[..., :1], windows(4)
    halo = soft(frame, 26)[..., :1] * 0.75 + soft(frame, 60)[..., :1] * 0.6
    down = (np.arange(N) / N)[:, None, None]
    pane = np.clip((down - 0.335) / 0.03, 0, 1) * np.clip((0.935 - down) / 0.04, 0, 1)
    pick = np.random.default_rng(3).choice(N * N, 90000, replace=False)
    pick = pick[pick // N > int(0.42 * N)]                               # its houses and its sand, not its sky
    before = terms(soft(home["asr"], 3).reshape(-1, 3)[pick])
    solve = np.linalg.inv(before.T @ before + 2.0 * np.eye(10)) @ before.T
    for f in FRAMES:
        lit = terms(flat) @ (solve @ soft(home[f], 3).reshape(-1, 3)[pick])
        strength = np.clip(np.median(lit) / np.median(flat), 0.35, 1.1)
        here = lit + strokes * strength
        rows = np.median(home[f][:int(0.44 * N), :int(0.9 * N)], axis=1)
        at = np.clip(np.arange(N) / (0.30 * N), 0, 1) * 0.40 * N
        above = np.stack([np.interp(at, np.arange(len(rows)), rows[:, c]) for c in range(3)], -1)[:, None]
        here = here * (1 - sky) + (above + strokes * strength * 0.9) * sky
        sand = np.median(home[f][int(0.93 * N):], axis=0)
        sand = np.stack([np.convolve(np.pad(sand[:, c], 60, "edge"), np.ones(121) / 121, "valid") for c in range(3)], -1)[None]
        on = np.clip((down - FOOT) / 0.03, 0, 1)
        here = here * (1 - on) + (sand + strokes * strength) * on
        plaster = tone(here, 420, 400, 600, 800)
        light = np.clip(plaster / tone(wall, 420, 400, 600, 800), 0.16, 1.22)
        shut = np.clip(here * (1 - tile) + wall * (light * 0.85 + light.mean() * 0.15) * tile, 0, 1)
        lamp = LAMP.get(f, 0)
        own = np.maximum(light, (WARM * 0.55 + 0.45) * lamp ** 0.35) if lamp else light
        clear = np.clip(here * (1 - tile) + wall * own * tile, 0, 1)
        clear = 1 - (1 - clear) * (1 - np.clip(halo * (1 - tile * 0.75) * lamp * 0.42, 0, 1) * WARM)
        # Through the glass: out of focus, a little grey, with the wall's light spread in it.
        dim = soft(shut, 13)
        dim = (dim * 0.88 + dim.mean(-1, keepdims=True) * 0.12) * 0.80 + np.clip(plaster * 1.12 + 0.03, 0, 1) * 0.20
        save(f"scene-apps-{f}", shut * (1 - pane) + dim * pane, 80)
        save(f"scene-apps-{f}-open", clear, 82)


if __name__ == "__main__":
    main()
