#!/usr/bin/env python3
"""Home's house at every hour, and its majlis, from paintings to the app's catalog.

**The house is the owner's own painting** (gpt/v37/reference-day.png and -night.png, 24 Dec 2026), and its walls stay his
paint at every hour. A repaint of the whole house, however close, made up walls of its own ("theres a lot of logical
issues with these building"). So the pictures the image model made from it (gpt/v38) are used for three things only:
- the light and the sky of the other hours: `relight` takes the change of colour from them, neighbourhood by
  neighbourhood, and lays it on his paint, so that no line of theirs can come through;
- the door shut, painted into his doorway on a close crop;
- two places where his painting itself didn't hold: a roof corner that ended in lumps, and the low wall down the lane,
  which stood in stubs.

    ~/.venvs/cv/bin/python -I scripts/build_village.py

Then, in this order: scripts/build_sky_between.py, build_ceiling.py, build_widget_assets.py, sample_ground.py.
"""
import json
import os

import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GPT = os.path.join(ROOT, "design", "illustrations", "gpt")
ASSETS = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
FRAMES = ["fajr", "dhuhr", "asr", "maghrib", "isha"]
SIDE = 1024

# The house, in the pixels of the owner's painting between LEFT and LEFT + WIDE.
LEFT, WIDE, TALL = 380, 1500, 667
UP = 675                                 # sky added above; the door's foot then stands at 82% of a square
MORE_SKY = 333                           # of which the pictures of the other hours painted this much
OUT = 1320                               # three pixels a point on the widest iPhone
DOORWAY = (812, 150, 1152, 566)          # the opening, its lit inner sides and the sill
CORNER = (1226, 6, 1400, 122)            # the roof's corner
LANE = (262, 296, 806, 556)              # the low wall down the lane, the long wall's corner and its foot
# Of those, only what the other hours' pictures show otherwise: there they still have the stubs, the stones, the lumps and
# the open leaves.
UNLIKE = [(268, 296, 533, 556), (580, 466, 745, 556), (1240, 8, 1392, 84), (838, 168, 1140, 566)]
WINDOWS = [(1318, 236, 1474, 398), (320, 352, 351, 379), (50, 352, 102, 410)]     # right to left


def read(*name):
    img = cv2.imread(os.path.join(GPT, *name))
    if img is None:
        raise SystemExit(f"missing {'/'.join(name)}")
    return img


def structure(img):
    """What stays when the light changes: local contrast evened out, then the strength of the edges."""
    g = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY).astype(np.float32)
    mean = cv2.GaussianBlur(g, (0, 0), 12)
    spread = np.sqrt(np.maximum(cv2.GaussianBlur(g * g, (0, 0), 12) - mean * mean, 1e-3) + 9)
    n = (g - mean) / spread
    edges = cv2.magnitude(cv2.Sobel(n, cv2.CV_32F, 1, 0, ksize=3), cv2.Sobel(n, cv2.CV_32F, 0, 1, ksize=3))
    edges = np.minimum(cv2.GaussianBlur(edges, (0, 0), 1.5), 4)
    return cv2.normalize(edges, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)


def flow(a, b):
    return cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM).calc(a, b, None)


def drift(a, b, where):
    d = np.linalg.norm(flow(a, b), axis=2)[where]
    return f"{np.median(d):.1f}/{np.percentile(d, 90):.1f}"


def aligned(master, img, solid, label, changed=()):
    """`img` on the master's geometry: a repaint drifts by a pixel or two. `solid`: where there are walls. `changed`:
    boxes whose contents are not the master's; they go along with the walls around them, themselves unbent."""
    h, w = master.shape[:2]
    keep = solid.copy()
    for x0, y0, x1, y1 in changed:
        keep[y0:y1, x0:x1] = 0
    sm, si = structure(master), structure(img)
    where = (keep > 0) & (sm > 60)
    before = drift(sm, si, where)
    warp = np.eye(2, 3, dtype=np.float32)
    try:
        _, warp = cv2.findTransformECC(sm.astype(np.float32), si.astype(np.float32), warp, cv2.MOTION_AFFINE,
                                       (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6), keep, 5)
    except cv2.error:
        print(label, "could not be fitted as a whole")
    img = cv2.warpAffine(img, warp, (w, h), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)
    si = structure(img)
    f, back = flow(sm, si), flow(si, sm)
    # Only what stands out in both pictures, moved by a few pixels at most, and found again on the way back: an hour's
    # own shadow on the sand is no wall that has moved.
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    there = cv2.remap(back, x + f[..., 0], y + f[..., 1], cv2.INTER_LINEAR)
    sure = ((keep > 0) & (sm > 45) & (si > 30) & (np.linalg.norm(f, axis=2) < 4.5)
            & (np.linalg.norm(f + there, axis=2) < 1.2)).astype(np.float32)
    # Whole details move, never single strokes, and what lies far from any edge stays.
    near = cv2.GaussianBlur(sure, (0, 0), 7)
    f = np.dstack([cv2.GaussianBlur(f[..., i] * sure, (0, 0), 7) for i in (0, 1)]) / np.maximum(near, .04)[..., None]
    out = cv2.remap(img, x + f[..., 0], y + f[..., 1], cv2.INTER_LANCZOS4, borderMode=cv2.BORDER_REPLICATE)
    print(f"{label}: off by {before} px (half of the edges / nine in ten), then {drift(sm, structure(out), where)}")
    return out


def relight(own, light, blind=(), sky=None, r=22, eps=5.0):
    """`own` in the light of `light`: in every small neighbourhood, the one change of colour (a 3x3 mix and a shift) that
    takes this paint to the other picture's. A line that is only in the other picture can't come through. `blind`: boxes
    where the two don't show the same thing; there the light is their surroundings', as so much more or less of each
    colour. `sky`: no wall takes its light from the sky's paint. Worked out at a quarter of the size (light has no fine
    detail) and laid on at full size."""
    h, w = own.shape[:2]
    small = lambda v: cv2.resize(v.astype(np.float32), (w // 4, h // 4), interpolation=cv2.INTER_AREA).astype(np.float64)
    a, b, k = small(own), small(light), np.ones((h, w), np.float32)
    for x0, y0, x1, y1 in blind:
        k[max(0, y0):y1, max(0, x0):x1] = 0
    if sky is not None:
        k[cv2.dilate(sky, np.ones((5, 5), np.uint8)) > 8] = 0
    k = np.maximum((small(k) > .99).astype(np.float64), 1e-5)
    blur = lambda by: (lambda v: cv2.GaussianBlur(v, (0, 0), by, borderType=cv2.BORDER_REFLECT))
    mean = blur(r * .6 / 4)
    m, c = _fit(a, b, k, mean, eps)
    # Far enough to see past them.
    wide = blur(18)
    total = wide(k)[..., None]
    more = np.clip((wide(b * k[..., None]) / total) / np.maximum(wide(a * k[..., None]) / total, 1), 0, 4)
    near = np.clip(mean(k) * 3 - .6, 0, 1)[..., None]
    m = m * near[..., None] + (more[..., None] * np.eye(3)) * (1 - near[..., None])
    c = c * near
    big = lambda v: cv2.resize(v.astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC).astype(np.float64)
    m = np.stack([big(m[..., i, :]) for i in range(3)], -2)
    p = own.astype(np.float64)
    return sum(p[..., i:i + 1] * m[..., i, :] for i in range(3)) + big(c)


def _fit(a, b, w, mean, eps):
    total = mean(w)[..., None]
    avg = lambda v: mean(v * w[..., None]) / total
    ma, mb = avg(a), avg(b)
    s = np.stack([avg(a[..., i:i + 1] * a).reshape(a.shape) - ma[..., i:i + 1] * ma for i in range(3)], -2)
    c = np.stack([avg(a[..., i:i + 1] * b).reshape(a.shape) - ma[..., i:i + 1] * mb for i in range(3)], -2)
    m = np.linalg.solve(s + eps * np.eye(3), c)
    m = np.stack([mean(m[..., i, :]) for i in range(3)], -2)
    return m, mb - sum(ma[..., i:i + 1] * m[..., i, :] for i in range(3))


def soft(shape, box, feather):
    """1 inside the box, melting to 0 at its edges."""
    x0, y0, x1, y1 = box
    y, x = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32)
    t = np.clip(np.minimum(np.minimum(x - x0, x1 - x), np.minimum(y - y0, y1 - y)) / feather, 0, 1)
    return (t * t * (3 - 2 * t))[..., None]


def over(under, top, mask):
    return under * (1 - mask) + top * mask


def save(name, img, quality=88):
    folder = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    kind = "png" if img.ndim == 3 and img.shape[2] == 4 else "jpg"
    for old in os.listdir(folder):
        if not old.endswith(".json"):
            os.remove(os.path.join(folder, old))
    cv2.imwrite(os.path.join(folder, f"{name}.{kind}"), img,
                [cv2.IMWRITE_PNG_COMPRESSION, 9] if kind == "png" else [cv2.IMWRITE_JPEG_QUALITY, quality, cv2.IMWRITE_JPEG_PROGRESSIVE, 1, cv2.IMWRITE_JPEG_OPTIMIZE, 1])
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": [{"idiom": "universal", "filename": f"{name}.{kind}", "scale": "3x"}],
                   "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")


def his(name, folder="v37"):
    return read(folder, name)[:, LEFT:LEFT + WIDE]


def crop_from(name, x0, master, solid, label, changed, own_colours=False):
    """A close crop the painter's hand went over again, back in its place: his size, his geometry, his colours."""
    img = cv2.resize(read("v38", name), (TALL, TALL), interpolation=cv2.INTER_AREA)
    x = x0 - LEFT
    here = master[:, x:x + TALL]
    boxes = [(max(0, a - x), b, min(TALL, c - x), d) for a, b, c, d in changed if c > x and a < x + TALL]
    img = aligned(here, img, solid[:, x:x + TALL], label, boxes).astype(np.float64)
    # Its own small shift of colour is taken out, read off what it left alone.
    same = np.ones((TALL, TALL), bool)
    same[560:] = False
    for a, b, c, d in boxes:
        same[b:d, a:c] = False
    a = np.dstack([img, np.ones((TALL, TALL))])[same]
    m = np.eye(4, 3) if own_colours else np.linalg.lstsq(a[::7], here[same].astype(np.float64)[::7], rcond=None)[0]
    out = master.astype(np.float64).copy()
    out[:, x:x + TALL] = np.dstack([img, np.ones((TALL, TALL))]) @ m
    return out


def strokes(patch, h, w, seed):
    """The brushwork of a bare piece of a painting, over `h` by `w` (build_illustrations.brushwork)."""
    from build_illustrations import brushwork
    return brushwork(patch.astype(np.float32), h, w, seed)


def canvas(walls, sky, open_sky, ground):
    """The square: his walls, the hour's sky behind them and carried on above, and its sand carried on below."""
    low = SIDE_OF - UP - TALL
    full = np.empty((SIDE_OF, WIDE, 3))
    k = open_sky.astype(np.float64)[..., None] / 255
    full[UP:UP + TALL] = walls * (1 - k) + sky[MORE_SKY:] * k
    full[UP - MORE_SKY:UP] = sky[:MORE_SKY]
    # Above that, the colour it was going towards, in its own strokes.
    rows = np.median(sky[:240], axis=1)
    y = np.arange(240)
    slope = np.array([np.polyfit(y, rows[:, c], 1)[0] for c in range(3)])
    more = UP - MORE_SKY
    away = np.arange(more, 0, -1)[:, None, None]
    top = np.median(sky[:10], axis=1).mean(0) - slope * 150 * (1 - np.exp(-away / 150)) + strokes(sky[10:230, 60:560], more, WIDE, 5)
    full[:more] = top
    join = 60
    t = (np.arange(join) / join)[:, None, None]
    lower = np.median(sky[:10], axis=1).mean(0) + strokes(sky[10:230, 60:560], join, WIDE, 6)
    full[more:more + join] = lower * (1 - t) + full[more:more + join] * t
    # The sand: from his sill down, one even tone (GroundTone) with its strokes.
    y0 = UP + 566
    tone = np.median(ground[560:600, 200:1300].reshape(-1, 3), axis=0)
    sand = tone + strokes(ground[570:660, 60:760], SIDE_OF - y0, WIDE, 9)
    t = np.clip((np.arange(SIDE_OF - y0) - 4) / 70, 0, 1)[:, None, None]
    t = t * t * (3 - 2 * t)
    under = np.concatenate([full[y0:UP + TALL], np.repeat(full[UP + TALL - 1:UP + TALL], low, 0)])
    full[y0:] = under * (1 - t) + sand * t
    return np.clip(full, 0, 255)


SIDE_OF = 1500


def put(name, img):
    save(name, cv2.resize(img.round().astype(np.uint8), (OUT, OUT), interpolation=cv2.INTER_AREA), quality=90)


def shape(points, feather):
    """1 inside the outline, melting over its edge."""
    m = np.zeros((TALL, WIDE), np.uint8)
    cv2.fillPoly(m, [np.array(points, np.int32)], 255, cv2.LINE_AA)
    return cv2.GaussianBlur(m, (0, 0), feather).astype(np.float64)[..., None] / 255


def as_wood(shut, here, there):
    """The shut door in another hour's light, read off the open left leaf (wood takes the light otherwise than lime), and
    as bright beside the wall as it is at dusk: the leaf stands turned from the light, the shut door faces it."""
    x0, y0, x1, y1 = LEAF
    full = lambda v: np.concatenate([v, np.full(v.shape[:-1] + (1,), 60.0)], -1)
    a = full(here[y0:y1, x0:x1]).reshape(-1, 4)
    m = np.linalg.solve(a.T @ a + 4e4 * np.eye(4), a.T @ there[y0:y1, x0:x1].reshape(-1, 3))
    out = np.clip(full(shut) @ m, 0, 255)
    light = lambda v, box: np.median(v[box[1]:box[3], box[0]:box[2]] @ np.array([.114, .587, .299]))
    door, wall = (900, 260, 1130, 500), (1170, 200, 1290, 420)
    return np.clip(out * (light(shut, door) / light(shut, wall)) / (light(out, door) / light(there, wall)), 0, 255)


# The opening inside its limewashed frame, the left leaf as it stands open, and where the sand begins (over it, his mist).
OPENING = [(844, 208), (1136, 168), (1137, 546), (1112, 560), (832, 544)]
LEAVES = [(889, 224), (1137, 202), (1137, 538), (889, 532)]
LEAF = (906, 250, 984, 505)
FOOT = [(1168, 420), (1560, 410), (1560, 566), (1168, 556)]                       # the right wall's foot, under his mist
SAND = [(-60, 414), (276, 474), (532, 510), (782, 532), (832, 548), (1112, 566), (1160, 560), (1176, 452), (1560, 430), (1560, 760), (-60, 760)]


def house():
    dusk, night = his("reference-day.png"), his("in/night-aligned.png", "v38")
    size = (TALL, WIDE)
    solid = np.zeros(size, np.uint8)
    solid[20:560] = 255
    solid[:300, :360] = 0
    hours = {}
    for f in ("dhuhr", "fajr", "maghrib"):
        t = cv2.resize(read("v38", f"scene-{f}.png"), (WIDE, MORE_SKY + TALL), interpolation=cv2.INTER_AREA)
        hours[f] = np.concatenate([t[:MORE_SKY], aligned(dusk, t[MORE_SKY:], solid, f, [DOORWAY])]).astype(np.float64)
    low = {f: t[MORE_SKY:] for f, t in hours.items()}
    # They have another wall's crest before the neighbours' window, and its end stood out over his low wall as a pale stub:
    # there, their own plain wall from beside the window, and the window's frame closed under it as it is over it.
    for t in low.values():
        clean = t.copy()
        clean[375:397, 316:362] = t[348:370, 352:398]
        clean[377:381, 324:348] = t[360:364, 324:348][::-1]
        t[:] = over(over(t, clean, np.maximum(soft(size, (316, 377, 362, 397), 2), soft(size, (346, 372, 364, 397), 1.5))), clean, soft(size, (323, 376, 349, 382), 1.5))

    # His painting, whole: the two places that didn't hold put right, then the door shut.
    changed = [DOORWAY, CORNER, LANE]
    lane = crop_from("lane-dusk-clean.png", 620, dusk, solid, "the lane", changed)
    shut_crop = crop_from("door-dusk-shut.png", 1100, dusk, solid, "the shut door", changed)
    dark_crop = crop_from("door-night-shut.png", 1100, night, solid, "the shut door by night", changed, own_colours=True)
    k_lane, k_corner, opening = soft(size, LANE, 14), soft(size, CORNER, 5), shape(OPENING, 1.2)
    whole = over(over(dusk.astype(np.float64), lane, k_lane), shut_crop, k_corner)
    # The open sky, off the clear blue of midday: filled from the top, so that no pale speck on a wall counts. At the roof's
    # corner, which midday still had in lumps, off his lilac.
    c0, c1, c2 = cv2.split(cv2.GaussianBlur(low["dhuhr"].astype(np.uint8), (0, 0), .8).astype(np.int16))
    blue = ((c0 > c2 + 6) & (np.arange(TALL)[:, None] < 330)).astype(np.uint8)
    c0, c1, c2 = cv2.split(cv2.GaussianBlur(np.clip(whole, 0, 255).astype(np.uint8), (0, 0), .8).astype(np.int16))
    x0, y0, x1, y1 = CORNER
    blue[y0:y1, x0:x1] = (c0 > c1 + 4)[y0:y1, x0:x1]
    cv2.floodFill(blue, np.zeros((TALL + 2, WIDE + 2), np.uint8), (300, 3), 2)
    sky = cv2.GaussianBlur((blue == 2).astype(np.uint8) * 255, (0, 0), .9)

    # The wall and the sand round the door without the lamp of the open one: from the shut one's crop, and beyond it from
    # the light of the same wall further off.
    near = soft(size, (560, 60, 1384, 760), 90)
    reach = UNLIKE + [(0, 0, 740, TALL)]
    # The level low wall, and the neighbours' house down to it, which no other picture has: his brushwork, between the
    # colours that mud and lime have at that hour on the long wall and on that house.
    mud_there, limed = (slice(225, 330), slice(545, 735)), (slice(196, 212), slice(560, 720))
    house_there, house_limed = (slice(290, 322), slice(410, 530)), (slice(282, 290), slice(412, 470))
    low_wall = shape([(280, 384), (531, 392), (528, 519), (275, 484)], 1.2)
    # The long wall's corner and foot, plain now, with stones and a stub before them in the others.
    # It ends at the door's limewashed frame, and melts into the wall above it.
    long_foot = np.minimum(shape([(541, 316), (552, 316), (556, 392), (752, 452), (764, 600), (520, 600)], 16),
                           shape([(541, 300), (795, 300), (779, 541), (528, 520)], 1))
    behind = shape([(437, 324), (543, 312), (533, 394), (324, 388), (326, 383), (354, 381), (356, 362), (437, 362)], 1.2)
    # Palms, houses and hills down the lane: too small to take a light by halves, so each hour's own picture.
    afar = shape([(-60, -60), (552, -60), (551, 215), (541, 316), (437, 328), (437, 366), (354, 366), (353, 383), (262, 384), (-60, 424)], 1.2)
    bright = whole @ np.array([.114, .587, .299])
    typical = lambda v, at: np.median(v[at].reshape(-1, 3), 0)
    def painted(there, mud_at, lime_at, where, shade):
        """His strokes in `where`: as mud up to their middling brightness, towards lime above it."""
        mud, lime = typical(there, mud_at) * shade, typical(there, lime_at)
        inside = bright[where[..., 0] > .5]
        middle, top = np.median(inside), np.percentile(inside, 98)
        t = np.clip((bright - middle * 1.12) / max(top - middle * 1.12, 1), 0, 1)[..., None]
        return (mud * np.minimum(bright / middle, 1.12)[..., None]) * (1 - t) + lime * t
    def unseen(v, there):
        v = over(v, painted(there, mud_there, limed, long_foot, .98), long_foot)
        v = over(v, painted(there, house_there, house_limed, behind, 1), behind)
        return over(v, painted(there, mud_there, limed, low_wall, .9), low_wall)
    shut = over(over(whole, relight(whole, shut_crop, reach, sky), near), shut_crop, opening)
    night_whole = over(night.astype(np.float64), relight(whole, night, UNLIKE, sky), np.maximum(k_lane, k_corner))
    night_whole = over(night_whole, night.astype(np.float64), afar)
    # The long wall's foot by night: plain mud, and on it the light that the open door throws there.
    foot_mud = painted(night.astype(np.float64), mud_there, limed, long_foot, .98)
    glow = cv2.GaussianBlur(np.clip(night - foot_mud, 0, None), (0, 0), 24)
    night_whole = over(unseen(night_whole, night.astype(np.float64)), 255 - (255 - foot_mud) * (1 - glow / 255), long_foot)
    lampless = whole * np.median(night[mud_there].reshape(-1, 3), 0) / np.median(whole[mud_there].reshape(-1, 3), 0)
    lampless = over(lampless, relight(whole, dark_crop, reach, sky), soft(size, (700, -400, 2400, 1200), 80))
    lamps = np.max([soft(size, (x0 - 30, y0 - 20, x1 + 30, y1 + 60), 26) for x0, y0, x1, y1 in WINDOWS[:1]], axis=0)
    plain = np.maximum(shape([(262, 384), (537, 392), (552, 190), (700, 175), (740, 60), (1560, 20), (1560, 620), (262, 560)], 3), 0)
    night_shut = over(over(unseen(night.astype(np.float64), night.astype(np.float64)), lampless, plain * (1 - lamps)), dark_crop, opening)
    night_shut = over(night_shut, painted(night.astype(np.float64), mud_there, limed, low_wall, .9), low_wall)
    sand, panes = shape(SAND, 9), np.max([soft(size, w, 5) for w in WINDOWS], axis=0)
    leaves, foot = shape(LEAVES, 1), shape(FOOT, 9)
    mist = [(1160, 440, WIDE, TALL), (0, 548, WIDE, TALL)]
    # One hour's sand as another's, by how bright it lies before the long wall.
    before = (slice(505, 530), slice(300, 520))
    as_sand = lambda v, like, at=before: v * np.median(like[at].reshape(-1, 3), 0) / np.median(v[at].reshape(-1, 3), 0)
    blind = UNLIKE + WINDOWS
    walls, opened, skies, ground = {}, {}, {}, {}
    for f, there in low.items():
        own = np.max([panes, sand, afar], axis=0)
        walls[f] = over(over(unseen(relight(shut, there, blind + mist, sky), there), there, own), as_wood(shut_crop, dusk.astype(np.float64), there), leaves)
        opened[f] = over(over(unseen(relight(whole, there, blind + mist, sky), there), there, own), there, opening)
        skies[f], ground[f] = hours[f], there
    # Asr is his dusk, its windows not lit yet; the sun hangs where he had the crescent.
    day = relight(low["dhuhr"], shut, blind + mist, sky)
    ground["asr"] = as_sand(low["dhuhr"], shut)
    walls["asr"], opened["asr"] = (over(over(over(v, day, panes), ground["asr"], sand), day, foot) for v in (shut, whole))
    moon = soft(size, (138, 156, 200, 216), 8)
    high = over(dusk.astype(np.float64), cv2.GaussianBlur(cv2.medianBlur(dusk, 61).astype(np.float64), (0, 0), 6)
                + strokes(dusk[40:150, 220:520], TALL, WIDE, 12), moon)
    skies["asr"], skies["isha"] = above(high), above(night.astype(np.float64))
    # A young crescent belongs to the evening: at dawn, the same height of sky a little to its right.
    x0, y0, x1, y1 = 128, 146, 210, 226
    rows = slice(MORE_SKY + y0, MORE_SKY + y1)
    k = soft((y1 - y0, x1 - x0), (0, 0, x1 - x0, y1 - y0), 16)
    skies["fajr"][rows, x0:x1] = over(skies["fajr"][rows, x0:x1], skies["fajr"][rows, x0 + 90:x1 + 90], k)
    # Night's sand: the sunset's, in the light the walls have. (His own dies away to black there.) The right wall's foot
    # lay under that same dark: plain mud, as the wall above it.
    mud = np.median(night[mud_there].reshape(-1, 3), 0)
    ground["isha"] = low["maghrib"] * (mud * .78) / np.median(low["maghrib"][before].reshape(-1, 3), 0)
    base = painted(night.astype(np.float64), mud_there, limed, foot, .92)
    walls["isha"], opened["isha"] = (over(over(v, ground["isha"], sand), base, foot) for v in (night_shut, night_whole))
    # What the lamp in the yard adds when the door stands open, to the frame, the wall and the sand before it: his own
    # night's, dying away from the sill.
    y, x = np.mgrid[0:TALL, 0:WIDE].astype(np.float64)
    away = np.exp(-(((x - 985) / np.where(x < 985, 300, 210)) ** 2 + (np.maximum(y - 545, 0) / 62) ** 2 + (np.maximum(545 - y, 0) / 330) ** 2) ** 1.3)
    lamp = cv2.GaussianBlur(np.clip(night.astype(np.float64) - np.minimum(night_shut, night), 0, None), (0, 0), 4) * away[..., None] * (1 - opening)
    for f, much in (("asr", .5), ("maghrib", 1), ("isha", 1)):
        if f == "maghrib":                              # its own last light, and the lamp's
            opened[f] = over(opened[f], 255 - (255 - low[f] * .75) * (1 - night_whole / 255), opening)
        only = lamp * much * (1 if f == "maghrib" else sand)
        opened[f] = 255 - (255 - np.clip(opened[f], 0, 255)) * (1 - only / 255)

    # Behind the roof's corner, where every picture still has the lumps: the same height of sky further left, as much
    # lighter or darker as the sky right above it is.
    x0, y0, x1, y1 = CORNER[0] - 20, CORNER[1], WIDE, CORNER[3]
    for f in FRAMES:
        rows, there = slice(MORE_SKY + y0, MORE_SKY + y1), slice(MORE_SKY + y0 - 40, MORE_SKY + y0 - 4)
        left = slice(360, 360 + x1 - x0)
        clear = skies[f][rows, left] * np.median(skies[f][there, x0:x1], (0, 1)) / np.maximum(np.median(skies[f][there, left], (0, 1)), 1)
        k = soft((y1 - y0, x1 - x0), (-1, 0, x1 - x0 + 60, y1 - y0 + 60), 24)
        skies[f][rows, x0:x1] = over(skies[f][rows, x0:x1], clear, k)
    # The two paintings put right, for the pages that offer Plus (build_illustrations.lane).
    open_night = canvas(opened["isha"], skies["isha"], sky, ground["isha"])[UP:UP + TALL]
    for name, v in (("day", over(whole, canvas(opened["asr"], skies["asr"], sky, ground["asr"])[UP:UP + TALL], k_corner)),
                    ("night", over(over(unseen(night.astype(np.float64), night.astype(np.float64)), night_whole, long_foot), open_night, k_corner))):
        cv2.imwrite(os.path.join(GPT, "v38", f"whole-{name}.png"), np.clip(v, 0, 255).round().astype(np.uint8))
    # On Home the night is seen small, in a lit room and beside bright cards: its walls a little lighter than painted.
    for v in (walls, opened):
        v["isha"] = 255 - (255 - np.clip(v["isha"], 0, 255)) * (1 - np.clip(v["isha"], 0, 255) / 255 * .34)
    for f in FRAMES:
        put(f"scene-house-{f}", canvas(walls[f], skies[f], sky, ground[f]))
        put(f"scene-house-{f}-open", canvas(opened[f], skies[f], sky, ground[f]))
    # What the sun is laid over.
    mask = np.zeros((SIDE_OF, WIDE), np.uint8)
    mask[:UP] = 255
    mask[UP:UP + TALL] = sky
    rgba = np.dstack([np.full((512, 512, 3), 255, np.uint8), cv2.resize(mask, (512, 512), interpolation=cv2.INTER_AREA)])
    save("scene-house-sky", rgba)
    # The three windows dark, laid over the night until the reading lights them.
    dark = over(lampless, relight(low["fajr"], lampless, blind + mist, sky), panes)
    for i, (x0, y0, x1, y1) in enumerate(WINDOWS, start=1):
        box = (x0 - 22, y0 - 16, x1 + 22, y1 + 40) if i == 1 else (x0 - 8, y0 - 6, x1 + 8, y1 + 12)
        a = np.zeros((SIDE_OF, WIDE, 4))
        a[UP:UP + TALL, :, :3] = dark
        a[UP:UP + TALL, :, 3:] = soft(size, box, 9) * 255
        a = cv2.resize(np.clip(a, 0, 255).round().astype(np.uint8), (OUT, OUT), interpolation=cv2.INTER_AREA)
        a[a[..., 3] == 0] = 0
        save(f"window-dark-{i}", a)


def above(low):
    """A picture of his with the sky the other hours' pictures have over it."""
    more = strokes(low[0:150, 90:500], MORE_SKY + 40, WIDE, 7)
    high, under = np.median(low[0:14, 90:500].reshape(-1, 3), 0), np.median(low[90:120, 90:500].reshape(-1, 3), 0)
    rise = np.minimum(np.arange(MORE_SKY)[::-1], 120)[:, None, None] * .6
    full = np.concatenate([high + (high - under) / 100 * rise + more[:MORE_SKY], low])
    for i in range(40):
        t = (i + .5) / 40
        full[MORE_SKY + i] = (high + more[MORE_SKY + i]) * (1 - t) + low[i] * t
    return full


def square(folder, name):
    img = read(folder, name)
    return img if img.shape[:2] == (SIDE, SIDE) else cv2.resize(img, (SIDE, SIDE), interpolation=cv2.INTER_AREA)


# The majlis, laid out in one-point perspective (gpt/v38/in/majlis-layin.png), 1024 across. The eye looks at EYE; the back
# wall stands AWAY from it, and its foot lies DOWN below the eye.
EYE, AWAY, DOWN = (512, 467), 700, 173
PANES = [(402, 353, 509, 442), (515, 353, 622, 442), (402, 448, 509, 537), (515, 448, 622, 537)]
LANTERN = (577, 722)


def sunlight(across, fall):
    """Where the sun lies on the floor through the four panes: each corner carried towards us by the sun's own slope."""
    m = np.zeros((SIDE * 4, SIDE * 4), np.uint8)
    for x0, y0, x1, y1 in PANES:
        pts = []
        for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):
            nearer = (DOWN - (y - EYE[1])) / fall
            size = AWAY / (AWAY - nearer)
            pts.append((EYE[0] + (x - EYE[0] + across * nearer) * size, EYE[1] + DOWN * size))
        cv2.fillPoly(m, [(np.array(pts) * 4).round().astype(np.int32)], 255)
    m = cv2.resize(m, (SIDE, SIDE), interpolation=cv2.INTER_AREA)
    return cv2.GaussianBlur(m, (0, 0), 2.2).astype(np.float64)[..., None] / 255


def on_layin(name):
    """The finished painting back on the lines it was laid out on. They share no texture, only the big shapes."""
    grey = lambda v: cv2.GaussianBlur(cv2.cvtColor(v, cv2.COLOR_BGR2GRAY), (0, 0), 3).astype(np.float32)
    drawn, img = square("v38/in", "majlis-layin.png"), square("v38", name)
    warp = np.eye(2, 3, dtype=np.float32)
    fit, warp = cv2.findTransformECC(grey(drawn), grey(img), warp, cv2.MOTION_AFFINE,
                                     (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6), None, 5)
    corners = np.array([[0, 0, 1], [SIDE, SIDE, 1]]) @ warp.T - np.array([[0, 0], [SIDE, SIDE]])
    print(f"majlis: fit {fit:.2f}, corners moved by {np.abs(corners).max():.1f} px")
    return cv2.warpAffine(img, warp, (SIDE, SIDE), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)


def majlis():
    """Inside that house: one painting, in the late afternoon. The other hours are the same paint under another light: as
    bright and as warm as the room was painted for that hour before (gpt/v37, whose perspective didn't hold), and after
    dark the lantern's, dying away from where it stands. Through the window, the owner's own lane at that hour, with the
    horizon at the height of our eyes."""
    room = on_layin("majlis-asr.png").astype(np.float64)
    wall = (slice(240, 310), slice(200, 820))
    tone = lambda v, at: np.median(v[at].reshape(-1, 3), 0)
    y, x = np.mgrid[0:SIDE, 0:SIDE].astype(np.float64)
    # Along the floor a step away from us is a short way up the picture.
    lamp = 1 / (1 + ((x - LANTERN[0]) / 210) ** 2 + ((y - LANTERN[1]) / np.where(y > LANTERN[1], 215, 150)) ** 2) ** 1.25
    flame = np.exp(-(((x - LANTERN[0]) / 7) ** 2 + ((y - LANTERN[1]) / 13) ** 2))
    burning = {"fajr": .30, "maghrib": .22, "isha": 1.0}
    size = np.clip((y - EYE[1]) / DOWN, 1, None)
    floor = np.clip((302 * size - np.abs(x - EYE[0])) / 6, 0, 1)
    for f in FRAMES:
        target = tone(square("v37", f"majlis-{f}.png"), (slice(255, 335), slice(200, 820)))
        gain = np.ones(3) if f == "asr" else target / tone(room, wall)
        if f == "isha":                                 # what little comes in at the window
            gain = gain * .62
        light = np.ones((SIDE, SIDE, 3)) * gain
        if f in burning:
            light = light + lamp[..., None] * np.array([.52, 1.0, 1.26]) * burning[f]
        else:                                           # where Home's sun stands at that hour, seen from in here
            sun = (sunlight(.05, 2.6) if f == "dhuhr" else sunlight(.9, 1.1)) * floor[..., None]
            light = light * (1 + sun * (np.array([.16, .24, .28]) if f == "dhuhr" else np.array([.22, .46, .62])))
        out = room * light
        out = np.where(out > 200, 200 + 55 * (1 - np.exp(-(out - 200) / 55)), out)       # nothing burns out
        if f in burning:
            out = 255 - (255 - out) * (1 - flame[..., None] * np.array([.55, .86, 1.0]))
        view = cv2.imread(os.path.join(ASSETS, f"scene-house-{f}.imageset", f"scene-house-{f}.jpg"))
        k = OUT / SIDE_OF
        view = view[round((UP + 105) * k):round((UP + 439) * k), round(12 * k):round(412 * k)]
        x0, y0, x1, y1 = PANES[0][0], PANES[0][1], PANES[3][2], PANES[3][3]
        seen = out.copy()
        seen[y0:y1, x0:x1] = cv2.resize(view, (x1 - x0, y1 - y0), interpolation=cv2.INTER_AREA)
        panes = np.max([soft((SIDE, SIDE), (a - 1, b - 1, c + 1, d + 1), 2) for a, b, c, d in PANES], axis=0)
        save(f"scene-majlis-{f}", np.clip(over(out, seen, panes), 0, 255).round().astype(np.uint8)[:FLOOR], quality=90)


# Where the majlis stops: more plain floor below the rug would only push the ceiling off the family's screen.
FLOOR = 910

if __name__ == "__main__":
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    if "--majlis" not in sys.argv:
        house()
    if "--house" not in sys.argv:
        majlis()
