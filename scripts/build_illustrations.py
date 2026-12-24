#!/usr/bin/env python3
"""Turns the generated illustrations into asset-catalog imagesets.

Prefers design/illustrations/gpt/<name>.png (gpt-image via Codex, see gpt-brief.md) and falls back
to design/illustrations/raw/ (FLUX.1 schnell). Run: python3 -I scripts/build_illustrations.py
"""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "design", "illustrations", "raw")
GPT = os.path.join(ROOT, "design", "illustrations", "gpt")
# FLUX file names for the few assets whose raw names differ.
FLUX_NAMES = {"door-closed": "door-closed-a", "door-open": "door-open-b", "window": "window-lit-a",
              "scene-night": "scene-night-lantern"}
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

def source(n):
    g = os.path.join(GPT, n + ".png")
    if os.path.exists(g):
        return g
    return os.path.join(RAW, FLUX_NAMES.get(n, n) + ".png")

def load(n, keep_alpha=False):
    img = Image.open(source(n))
    if keep_alpha and img.mode in ("RGBA", "LA") and img.getextrema()[-1][0] < 250:
        return img.convert("RGBA")
    return img.convert("RGB")

def center_square(img):
    w, h = img.size
    s = min(w, h)
    return img.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s))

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
    img = load(name, keep_alpha=True)
    if img.mode == "RGBA":                      # true transparency: crop to the disc
        img = center_square(img.crop(img.getchannel("A").getbbox()))
        img = img.resize((size, size), Image.LANCZOS)
        # Fill any see-through patches inside the disc with the disc colour (sampled near the rim).
        px = img.load()
        samples = [px[int(size * x), int(size * y)] for x, y in ((0.5, 0.06), (0.12, 0.3), (0.88, 0.3), (0.06, 0.5), (0.94, 0.5))]
        samples = [p for p in samples if p[3] > 240] or [(200, 160, 120, 255)]
        disc = tuple(sorted(samples, key=lambda p: sum(p[:3]))[len(samples) // 2][:3]) + (255,)
        base = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(base).ellipse((1, 1, size - 2, size - 2), fill=disc)
        base.alpha_composite(img)
        img = base
        mask = Image.new("L", (size * 4, size * 4), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
        alpha = Image.composite(img.getchannel("A"), Image.new("L", img.size, 0), mask.resize((size, size), Image.LANCZOS))
        img.putalpha(alpha)
        imageset(name, img)
        return
    img = center_square(img).resize((1024, 1024), Image.LANCZOS)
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
    img = load(name, keep_alpha=True)
    if img.mode == "RGBA":
        out = img.crop(img.getchannel("A").getbbox())
    else:
        m = bg_mask(img, tol=40).filter(ImageFilter.MaxFilter(3))
        out = img.convert("RGBA"); out.putalpha(m)
        out = out.crop(m.getbbox())
    w, h = out.size
    sc = size / max(w, h)
    out = out.resize((max(1, int(w * sc)), max(1, int(h * sc))), Image.LANCZOS)
    imageset("window", out)

def square(name, size, fmt="jpg", inset=0.0):
    img = center_square(load(name))
    if inset:
        w = img.size[0]; d = int(w * inset)
        img = img.crop((d, d, w - d, w - d))
    imageset(name, img.resize((size, size), Image.LANCZOS), fmt=fmt)

def imageset_variants(name, entries):
    """entries: list of (PIL image, fmt, appearance or None). Writes one imageset with a dark variant."""
    d = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    images = []
    for img, fmt, appearance in entries:
        fn = f"{name}{'-dark' if appearance == 'dark' else ''}.{'jpg' if fmt == 'jpg' else 'png'}"
        path = os.path.join(d, fn)
        if fmt == "jpg":
            img.convert("RGB").save(path, "JPEG", quality=84, optimize=True, progressive=True)
        else:
            img.save(path, "PNG", optimize=True)
        entry = {"idiom": "universal", "filename": fn, "scale": "3x"}
        if appearance:
            entry["appearances"] = [{"appearance": "luminosity", "value": appearance}]
        images.append(entry)
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}},
              open(os.path.join(d, "Contents.json"), "w"), indent=2)

def blend_bottom(img, color, start=0.84):
    """Fades the bottom of a full-bleed scene into the app's exact page colour, so it melts into the UI."""
    img = img.convert("RGB")
    w, h = img.size
    solid = Image.new("RGB", (w, h), color)
    mask = Image.new("L", (1, h), 0)
    for y in range(h):
        t = (y / h - start) / (1 - start)
        mask.putpixel((0, y), int(255 * max(0, min(1, t)) ** 1.3))
    return Image.composite(solid, img, mask.resize((w, h)))

def hero(name, day, night):
    if not (os.path.exists(os.path.join(GPT, day + ".png")) and os.path.exists(os.path.join(GPT, night + ".png"))):
        return
    d = blend_bottom(Image.open(os.path.join(GPT, day + ".png")), (0xFB, 0xF4, 0xE6))
    n = blend_bottom(Image.open(os.path.join(GPT, night + ".png")), (0x13, 0x15, 0x24))
    imageset_variants(name, [(d, "jpg", None), (n, "jpg", "dark")])

def cutout(name, max_side=600):
    g = os.path.join(GPT, name + ".png")
    if not os.path.exists(g):
        return
    img = Image.open(g).convert("RGBA")
    box = img.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    pad = int(max(img.size) * 0.01)
    box = (max(0, box[0] - pad), max(0, box[1] - pad), min(img.width, box[2] + pad), min(img.height, box[3] + pad))
    img = img.crop(box)
    sc = max_side / max(img.size)
    if sc < 1:
        img = img.resize((round(img.width * sc), round(img.height * sc)), Image.LANCZOS)
    imageset(name, img)

def door_cutout(img, box=(330, 712, 692, 1294), feather=14, height=360):
    """The Today door (lintel to doorstep) cut from a 1024x1536 Today painting, edges feathered
    except at the bottom, where the doorstep stands on the house's base line."""
    from PIL import ImageDraw, ImageFilter
    door = img.convert("RGBA").crop(box)
    w, h = door.size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rectangle((feather, feather, w - feather, h + feather), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(feather / 2))
    door.putalpha(mask)
    return door.resize((round(w * height / h), height), Image.LANCZOS)

def home_door(img, height=360):
    """Home's main door (v10/v14): the wooden lintel and the door below it, cut exactly along their
    edges so the family house shows the very door Home shows, closed or open, in the same light."""
    from PIL import ImageDraw, ImageFilter
    lintel, door = (240, 661, 378, 681), (251, 676, 365, 892)
    box = (lintel[0], lintel[1], lintel[2], door[3])
    cut = img.convert("RGBA").crop(box)
    mask = Image.new("L", cut.size, 0)
    d = ImageDraw.Draw(mask)
    d.rectangle((0, 0, lintel[2] - box[0], lintel[3] - box[1]), fill=255)
    d.rectangle((door[0] - box[0], door[1] - box[1], door[2] - box[0], door[3] - box[1]), fill=255)
    cut.putalpha(mask.filter(ImageFilter.GaussianBlur(0.6)))
    w, h = cut.size
    return cut.resize((round(w * height / h), height), Image.LANCZOS)

def window_pair(names=("window-dark", "window-lit"), height=180):
    paths = [os.path.join(GPT, n + ".png") for n in names]
    if not all(os.path.exists(p) for p in paths):
        return
    imgs = [Image.open(p).convert("RGBA") for p in paths]
    boxes = [i.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox() for i in imgs]
    box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    for n, i in zip(names, imgs):
        c = i.crop(box)
        imageset(n, c.resize((round(c.width * height / c.height), height), Image.LANCZOS))

def texture(name, size=1024):
    g = os.path.join(GPT, name + ".png")
    if os.path.exists(g):
        imageset(name, center_square(Image.open(g).convert("RGB")).resize((size, size), Image.LANCZOS), fmt="jpg")

def app_icon():
    """v30 (23 Dec 2026): the house's door tower drawn flat, with hard, simple edges: five shapes (sky, tower,
    vents, door, its light on the ground), so it reads at the size of a thumbnail. It replaced v27, a cut from
    Home's own painting ("it seems to be using the high fidelity painting ... make it a bit more simple edged",
    owner). Light: clay at dusk. Dark appearance: the same tower at Isha. Tinted: a greyscale of the dark one,
    levels stretched so the lit door leads."""
    icon_dir = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "AppIcon.appiconset")
    light, dark = os.path.join(GPT, "v30", "raw", "icon2-clay.png"), os.path.join(GPT, "v30", "raw", "icon2-night.png")
    if os.path.exists(light) and os.path.exists(dark):
        g = light
        night = Image.open(dark).convert("RGB").resize((1024, 1024), Image.LANCZOS)
        night.save(os.path.join(icon_dir, "AppIcon-dark.png"), "PNG", optimize=True)
        # Levels stretched, and a gamma that sinks the sky so the tower stands light on dark.
        grey = night.convert("L").filter(ImageFilter.MedianFilter(5))
        hist, total = grey.histogram(), 1024 * 1024
        cum = [sum(hist[:i + 1]) for i in range(256)]
        lo = next(i for i in range(256) if cum[i] >= total * 0.02)
        hi = next(i for i in range(256) if cum[i] >= total * 0.995)
        grey = grey.point(lambda v: round(255 * max(0.0, min(1.0, (v - lo) / max(1, hi - lo))) ** 1.35))
        grey.convert("RGB").save(os.path.join(icon_dir, "AppIcon-tinted.png"), "PNG", optimize=True)
    else:
        g = os.path.join(GPT, "app-icon.png")
    if not os.path.exists(g):
        return
    img = center_square(Image.open(g).convert("RGB")).resize((1024, 1024), Image.LANCZOS)
    img.save(os.path.join(icon_dir, "AppIcon.png"), "PNG", optimize=True)
    img.resize((1024, 1024)).save(os.path.join(ROOT, "design", "icon-1024.png"), "PNG", optimize=True)
    # The locked apps' screen wears the night one.
    if os.path.exists(dark):
        shield = os.path.join(ROOT, "Extensions", "LockScreen", "Assets.xcassets", "ShieldIcon.imageset")
        for scale, side in ((2, 120), (3, 180)):
            mask = Image.new("L", (side * 4, side * 4), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, side * 4 - 1, side * 4 - 1), radius=side * 0.9, fill=255)
            face = Image.open(dark).convert("RGB").resize((side, side), Image.LANCZOS)
            face.putalpha(mask.resize((side, side), Image.LANCZOS))
            face.save(os.path.join(shield, f"shield-icon@{scale}x.png"), "PNG", optimize=True)
    imageset("AppIconPreview", img.resize((120, 120), Image.LANCZOS))

def house_scene():
    """v10: the big house on Home (see SkyMoment). Five frames, one per prayer; a sky-only mask from
    the midday frame so the sun sets behind the roofs; the painted sun and moon on black (drawn with
    a screen blend, so the black disappears). Run scripts/build_vents.py --clean after it: the Isha
    frame was painted with two streaks of light no lamp casts."""
    src = os.path.join(GPT, "v10")
    # Frames lined up on the midday geometry by scripts/align_house_frames.py.
    aligned = os.path.join(src, "aligned")
    for f in ["fajr", "dhuhr", "asr", "maghrib", "isha"]:
        p = os.path.join(aligned, f"house-{f}.png")
        if not os.path.exists(p):
            p = os.path.join(src, f"house-{f}.png")
        if os.path.exists(p):
            imageset(f"scene-house-{f}", Image.open(p).convert("RGB"), fmt="jpg", quality=86)
        # The same frame with the main door open, once today's reading is done (v14; made by
        # scripts/compose_open_door.py, which changes only the doorway).
        q = os.path.join(GPT, "v14", f"house-{f}-open.png")
        if os.path.exists(q):
            imageset(f"scene-house-{f}-open", Image.open(q).convert("RGB"), fmt="jpg", quality=86)
    noon = os.path.join(src, "house-dhuhr.png")
    if os.path.exists(noon):
        img = Image.open(noon).convert("RGB").resize((512, 512), Image.LANCZOS)
        px = img.load(); m = Image.new("L", img.size, 0); mp = m.load()
        w, h = img.size
        for y in range(h):
            for x in range(w):
                r, g, b = px[x, y]
                # Sky is blue (b above r); plaster, doors and ground are warm.
                mp[x, y] = 255 if b > r + 8 and y < h * 0.7 else 0
        # Fill the sky from the top only, so blue-ish specks on the walls never let the sun through.
        from PIL import ImageDraw as D
        filled = m.copy(); D.floodfill(filled, (w // 2, 2), 128)
        m = filled.point(lambda v: 255 if v == 128 else 0).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
        mask = Image.new("RGBA", img.size, (255, 255, 255, 0)); mask.putalpha(m)
        imageset("scene-house-sky", mask)
    sprites = os.path.join(src, "sprites.png")
    if os.path.exists(sprites):
        img = Image.open(sprites).convert("RGB")
        w, h = img.size
        for name, box in [("sprite-sun", (0, 0, w // 2, h)), ("sprite-moon", (w // 2, 0, w, h))]:
            half = img.crop(box)
            # Square crop centred on the brightest area, big enough for the glow.
            gray = half.convert("L").point(lambda v: 255 if v > 24 else 0)
            bb = gray.getbbox() or (0, 0, half.size[0], half.size[1])
            cx, cy = (bb[0] + bb[2]) // 2, (bb[1] + bb[3]) // 2
            r = max(bb[2] - bb[0], bb[3] - bb[1]) // 2 + 12
            sq = half.crop((cx - r, cy - r, cx + r, cy + r)).resize((240, 240), Image.LANCZOS)
            # The sun's glow reaches the square's edge; the moon's crescent tips do too, but its
            # background is already black, so only the sun is feathered.
            imageset(name, feather_to_black(sq) if name == "sprite-sun" else sq, fmt="jpg", quality=90)

def feather_to_black(img, inner=0.62):
    """Fades a sprite to pure black towards its edge. The sprites are drawn with a screen blend, so
    any grey left at the square's edge lightens a square of sky around the sun or moon (Codex,
    r20); black adds nothing."""
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot((xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2))
    k = np.clip((1.0 - d) / (1.0 - inner), 0, 1) ** 1.5
    a = np.asarray(img.convert("RGB")).astype(np.float32) * k[..., None]
    return Image.fromarray(a.astype(np.uint8))

def lastten_scene():
    """v15: the Last Ten as a trail (`gpt/v15/lastten-trail-a.png`): a night path through the dunes
    to the Eid crescent. The app places the ten nights on the path (owner, 15 Dec 2026: a mushaf
    on a wall "looks dumb"; he asked for a trail of progression)."""
    path = os.path.join(GPT, "v15", "lastten-trail-a.png")
    if os.path.exists(path):
        base, lit = lastten_light(Image.open(path).convert("RGB"))
        imageset("scene-lastten", base, fmt="jpg", quality=86)
        imageset("scene-lastten-lit", lit, fmt="jpg", quality=86)

def lastten_light(img):
    """The trail painting twice: moonlit, its path a little dimmer and cooler than painted, so the
    way ahead reads as not walked yet; and lit, the same path glowing with warm lamplight (whiter
    along its middle, spilling a little onto the sand). The app shows the lit one along the path
    only as far as the nights are kept, fading out towards the night still to do (owner, 17 Dec
    2026: "the trail light up with a gradient towards the last incompleted day", not a line drawn
    over it). Both are the same painting, so the light sits exactly on the painted path."""
    import cv2
    a = np.asarray(img).astype(np.float32) / 255
    s = a.shape[0]
    lum = a @ np.array([0.299, 0.587, 0.114], np.float32)
    # The path: the pale sand below the horizon, joined up, the piece that reaches the foot.
    m = (lum > 0.36)
    m[: int(0.372 * s)] = False
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    _, lab = cv2.connectedComponents(m)
    path = (lab == lab[int(0.986 * s), int(0.49 * s)]).astype(np.float32)
    soft = np.clip((lum - 0.30) / 0.12, 0, 1)
    pm = cv2.GaussianBlur(np.minimum(cv2.dilate(path, np.ones((7, 7), np.uint8)), soft), (0, 0), 1.0)[..., None]
    # How near the middle of the path each pixel is (1 on the centre line).
    dist = cv2.distanceTransform((path > 0.5).astype(np.uint8), cv2.DIST_L2, 5)
    core = np.clip(dist / (cv2.dilate(dist, np.ones((41, 41), np.uint8)) + 1e-3), 0, 1)[..., None]
    # Moonlit: 72% as bright, a third of the way to the dunes' blue-grey.
    dune = np.array([0.27, 0.27, 0.33], np.float32)
    base = a * (1 - pm) + (a * 0.72 * 0.65 + dune * 0.35) * pm
    # Lit: the sand's own texture in lamplight, whiter along the middle, with a warm bloom.
    t = (lum / np.median(lum[path > 0.5]))[..., None]
    glow = np.clip(np.array([1.0, 0.78, 0.48], np.float32) * t * 1.08, 0, 1)
    k = 0.22 * core ** 2
    glow = glow * (1 - k) + np.array([1.0, 0.92, 0.76], np.float32) * k
    lit = a * (1 - pm) + glow * pm
    g = pm[..., 0]
    bloom = (np.clip(cv2.GaussianBlur(g, (0, 0), 5) * 0.45 + cv2.GaussianBlur(g, (0, 0), 20) * 0.6, 0, 1)
             * (1 - g) * 0.42)[..., None]
    lit = 1 - (1 - lit) * (1 - np.array([1.0, 0.70, 0.38], np.float32) * bloom)
    out = lambda x: Image.fromarray((np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8))
    return out(base), out(lit)

def plain_wall(img):
    """The strip of wall between the beams and the window, plain. v28 painted Home's three vents in
    its middle, exactly where the family's name sits on the screen, so an ordinary name ran into them
    (23 Dec 2026). The plaster comes from the same strip, a little to the left, on the light the wall
    has either side of the vents."""
    a = np.asarray(img).astype(np.float32)
    x0, x1, y0, y1, pad = 452, 572, 264, 346, 12
    soft = np.asarray(img.filter(ImageFilter.GaussianBlur(9))).astype(np.float32)
    left, right = soft[y0:y1, x0 - 6:x0 + 2].mean(axis=1), soft[y0:y1, x1 - 2:x1 + 6].mean(axis=1)
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    light = left[:, None] * (1 - t) + right[:, None] * t
    shift = 140
    grain = a[y0:y1, x0 - shift:x1 - shift] - soft[y0:y1, x0 - shift:x1 - shift]
    ys, xs = np.mgrid[0:y1 - y0, 0:x1 - x0]
    edge = np.minimum.reduce([xs, x1 - x0 - 1 - xs, ys, y1 - y0 - 1 - ys]) / pad
    m = np.clip(edge, 0, 1)[..., None]
    a[y0:y1, x0:x1] = a[y0:y1, x0:x1] * (1 - m) + (light + grain) * m
    return Image.fromarray(np.clip(a, 0, 255).round().astype(np.uint8))


def majlis_scene():
    """The family tab's painting, built under the `scene-majlis-*` names the app reads, one frame
    per prayer. History: v17 (a flat orange courtyard) and v20 (a rich 3/4 majlis) were rejected
    for not matching Home's painting; v21-v26 painted the house's courtyard from Home's own frames
    (one wall, then towers and doors, then v26's roofed gallery on mud columns). the owner, 18 Dec 2026,
    on v26: "i still dont get the logic of this": a front-on facade reads as standing outside
    another building, however correct the courtyard is.
    v28 (gpt-brief-v28-majlis-inside.md) is inside the majlis: the roof over us (the tamarisk beams
    whose ends poke out of Home's walls, running toward us, with palm-frond matting between them),
    the back wall front-on with one window whose open shutters show the hour's sky, and the
    family's rug, cushions, rehal and lantern on the floor. By day the window's light falls on the
    floor; at Isha the lantern is the room's only light. The painting is laid out for the screen's
    crop (MajlisScene: bottom-aligned in a 402x334pt window), so the plain floor below the rug is
    trimmed here and the beams stay in view under the clock."""
    for f in ["fajr", "dhuhr", "asr", "maghrib", "isha"]:
        path = os.path.join(GPT, "v28", f"majlis-{f}.png")
        img = Image.open(path).convert("RGB").resize((1024, 1024), Image.LANCZOS)
        img = plain_wall(img).crop((0, 0, 1024, MAJLIS_FLOOR_CUT))
        imageset(f"scene-majlis-{f}", img, fmt="jpg", quality=86)


# Where the majlis painting stops: the plain floor below the rug (whose foot is at about 84%) would
# only push the ceiling off the top of the Family screen.
MAJLIS_FLOOR_CUT = 910


def brushwork(patch, h, w, seed, ph=96, pw=150):
    """The strokes of a bare piece of a painting (its light taken out), laid over `h` by `w`: many small pieces of it,
    overlapping, each the way it was painted. Turned over they made diamonds, and one piece repeated shows."""
    soft = np.asarray(Image.fromarray(patch.astype(np.uint8)).filter(ImageFilter.GaussianBlur(12))).astype(np.float32)
    grain = (patch - soft)[8:-8, 8:-8]
    ph, pw = min(ph, grain.shape[0] - 2), min(pw, grain.shape[1] - 2)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:ph, 0:pw]
    k = (np.sin(np.pi * (yy + .5) / ph) * np.sin(np.pi * (xx + .5) / pw))[..., None]
    out, power = np.zeros((h + 3 * ph, w + 3 * pw, 3), np.float32), np.zeros((h + 3 * ph, w + 3 * pw, 1), np.float32)
    for y in range(0, h + ph, max(1, ph // 3)):
        for x in range(0, w + pw, pw // 3):
            sy, sx = rng.integers(0, grain.shape[0] - ph), rng.integers(0, grain.shape[1] - pw)
            oy, ox = y + rng.integers(0, max(2, ph // 6)), x + rng.integers(0, pw // 6)
            out[oy:oy + ph, ox:ox + pw] += grain[sy:sy + ph, sx:sx + pw] * k
            power[oy:oy + ph, ox:ox + pw] += k * k
    return (out / np.sqrt(np.maximum(power, 1e-3)))[ph // 2:ph // 2 + h, pw // 2:pw // 2 + w]


def lane():
    """v37 (24 Dec 2026): the owner's own two paintings, cropped to the lane and the open door, for the pages that offer
    Plus: the night, and the dusk for the hours of daylight. More of their sky is laid on above for the clock and the
    back button. They were painted to die away at the foot; here the page's own light goes on from there, so the ground
    keeps the colour it has at the doorstep (`GroundTone.ground`) all the way down."""
    x0, x1, up, step = 430, 1640, 190, 540
    for name, f in (("night", "night"), ("evening", "day")):
        a = np.asarray(Image.open(os.path.join(GPT, "v37", f"reference-{f}.png")).convert("RGB")).astype(np.float32)
        base = a[:, x0:x1].copy()
        w = x1 - x0
        # Bare sand, in front of the long wall.
        sand = brushwork(a[505:560, 620:1080], base.shape[0] - step, w, 11)
        tone = np.median(base[step - 6:step + 6].reshape(-1, 3), axis=0)
        for y in range(step, base.shape[0]):
            away = min(1, max(0, (y - step - 14) / 46))
            lifted = base[y] + (tone - np.median(base[y], axis=0))
            base[y] = lifted * (1 - away) + (tone + sand[y - step]) * away
        # Only sky; the crescent hangs lower.
        sky = brushwork(a[0:150, 470:880], up + 40, w, 7)
        high = np.median(a[0:14, 470:880].reshape(-1, 3), axis=0)
        low = np.median(a[90:120, 470:880].reshape(-1, 3), axis=0)
        rise = np.minimum(np.arange(up)[::-1], 120)[:, None, None] * 0.6
        full = np.concatenate([high + (high - low) / 100 * rise + sky[:up], base], axis=0)
        for i in range(36):                           # joined over the sky alone, never over a merlon
            t = (i + .5) / 36
            own = np.abs(base[i] - high).max(axis=1) < 26
            full[up + i, own] = (high + sky[up + i])[own] * (1 - t) + base[i][own] * t
        imageset(f"scene-lane-{name}", Image.fromarray(np.clip(full, 0, 255).round().astype(np.uint8)), fmt="jpg", quality=90)

def main():
    os.makedirs(ASSETS, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}},
              open(os.path.join(ASSETS, "Contents.json"), "w"), indent=2)
    for a in ["avatar-baba", "avatar-mama", "avatar-son", "avatar-daughter", "avatar-jadd", "avatar-jaddah"]:
        avatar(a)
    # The v2 hero paintings are retired: onboarding draws Home's house (SkyPainting).
    house_scene()
    lastten_scene()
    majlis_scene()
    lane()
    # Retired pictures (the doors, the cut-outs, the cartoon icons, the old scenes) are no longer
    # built: no screen draws them, and they were half the app's size (23 Dec 2026). Their sources
    # stay in design/illustrations.
    app_icon()
    print("done:", sorted(os.listdir(ASSETS)))

if __name__ == "__main__":
    main()
