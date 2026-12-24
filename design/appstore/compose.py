#!/usr/bin/env python3
"""App Store screenshots (1290x2796): the phone in the light of the hour its screen shows, under a headline in that
hour's painted sky. The day runs from Fajr to the Last Ten nights across the six frames.

Behind the phone there is only sky, and the ground's colour it falls to, as on the app's own pages: the house is on the phone's screen, and pieces of it out of focus at the edges said nothing (25 Dec 2026).

    ~/.venvs/cv/bin/python -I design/appstore/compose.py <shots-dir> <out-dir>

<shots-dir> holds CI captures (1206x2622) named as in FRAMES, preferably "<screen>+ship" ones
(ScreenshotMode.shipping), which show the lock only if it ships: screenshot builds always show the lock
(its tab, «وتُفتح تطبيقاتك» on Home) for design review, and until Family Controls is granted
(FeatureFlags.lockEntitled) the store must not show it. Text is shaped with Raqm (PIL) in
the app's fonts. Headlines reuse the app's own wording where possible; the owner proofreads them like
the app text.
"""
import os, sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1290, 2796
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
ART = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")
FONTS = os.path.join(ROOT, "App", "Resources", "Fonts")

CREAM, INK = (245, 237, 223), (30, 27, 46)

# (capture, painting, how much of it from the top is clear sky, dark?, headline, subline). Order and copy after a Codex
# conversion review (17 Dec 2026): the family house leads (what no other Qur'an app has), dawn and night Home
# side by side show the scene following the day, reading said plainly. No frame advertises the
# lock or the prayer pause's locked apps until Family Controls is granted (FeatureFlags.lockEntitled).
FRAMES = [
    ("circle", "scene-house-asr", 0.42, False,
     "ختمة تجمع العائلة", "نوزّع أجزاء القرآن الثلاثين بينكم تلقائيًا"),
    ("home-dawn", "scene-house-fajr", 0.42, True,
     "قراءتك بعد كل صلاة", "خطة رمضان توزّع صفحاتك على صلواتك الخمس"),
    ("home-night", "scene-house-isha", 0.42, True,
     "بيتك يتبع يومك", "من الفجر إلى العشاء، على مواقيت مدينتك"),
    ("reader-pages-focus", "scene-house-dhuhr", 0.42, False,
     "مصحف بلا إعلانات", "بالرسم العثماني، ويحفظ موضع قراءتك"),
    ("completion-khatmah", "scene-house-maghrib", 0.42, True,
     "ينفتح باب البيت", "حين تكتمل ختمتك"),
    ("lastten", "scene-lastten", 0.34, True,
     "درب العشر الأواخر", "تضيء كل ليلة على الدرب حين تُسجَّل أعمالها"),
]

PHONE_W = 960                  # the capture's width on the frame
BEZEL = 16
PHONE_TOP = 600


def painting(name):
    folder = os.path.join(ART, name + ".imageset")
    f = next(x for x in os.listdir(folder) if x.endswith((".jpg", ".png")))
    return Image.open(os.path.join(folder, f)).convert("RGB")


def background(name, sky):
    """The painting's sky across the top, as large as the frame is wide or larger, going down into the
    colour the painting stands on."""
    art = np.asarray(painting(name)).astype(np.float32)
    ground = np.median(art[int(len(art) * 0.93):].reshape(-1, 3), axis=0)
    top = Image.fromarray(art[:int(len(art) * sky)].astype(np.uint8))
    # One star, enlarged and alone beside the phone, looked like dust.
    calm = top.filter(ImageFilter.MedianFilter(9))
    lone = np.asarray(top).astype(np.int16).max(axis=2) - np.asarray(calm).astype(np.int16).max(axis=2) > 40
    top = Image.composite(calm, top, Image.fromarray((lone * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)))
    tall = 1500
    s = max(W / top.width, tall / top.height)
    top = top.resize((round(top.width * s), round(top.height * s)), Image.LANCZOS)
    x = (top.width - W) // 2
    top = np.asarray(top.crop((x, top.height - tall, x + W, top.height))).astype(np.float32)
    # Its last colour runs on down, and from there to the ground's.
    low = np.median(top[-60:].reshape(-1, 3), axis=0)
    down = np.clip((np.arange(H, dtype=np.float32) - 1100) / 1300, 0, 1)
    down = (down * down * (3 - 2 * down))[:, None, None]
    img = np.broadcast_to(low * (1 - down) + ground * down, (H, W, 3)).copy()
    fade = np.clip((tall - np.arange(tall, dtype=np.float32)) / 700, 0, 1)
    fade = (fade * fade * (3 - 2 * fade))[:, None, None]
    img[:tall] = top * fade + img[:tall] * (1 - fade)
    # A little grain, or the long fall shows its steps.
    img += np.random.default_rng(7).normal(0, 1.1, (H, W, 1))
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def rounded_mask(size, radius, scale=4):
    w, h = size
    m = Image.new("L", (w * scale, h * scale), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, w * scale - 1, h * scale - 1), radius=radius * scale, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def phone(capture, dark=False):
    """The capture in a slim dark bezel with a faint light rim (brighter on a night sky, where the
    bezel would sink into it), corners concentric."""
    shot = Image.open(capture).convert("RGB")
    sw = PHONE_W
    sh = round(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    r_in = round(sw * 0.118)
    w, h = sw + 2 * BEZEL, sh + 2 * BEZEL
    body = Image.new("RGBA", (w, h), (12, 12, 16, 255))
    body.putalpha(rounded_mask((w, h), r_in + BEZEL))
    rim = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((1, 1, w - 2, h - 2), radius=r_in + BEZEL - 1,
                                          outline=(255, 255, 255, 110 if dark else 70), width=3)
    body = Image.alpha_composite(body, rim)
    body.paste(shot, (BEZEL, BEZEL), rounded_mask((sw, sh), r_in))
    return body


def shadow(size, radius, blur=60, alpha=110):
    w, h = size
    pad = blur * 3
    s = Image.new("L", (w + 2 * pad, h + 2 * pad), 0)
    ImageDraw.Draw(s).rounded_rectangle((pad, pad, pad + w, pad + h), radius=radius, fill=alpha)
    return s.filter(ImageFilter.GaussianBlur(blur)), pad


def text_block(draw, text, font, y, fill, max_w):
    """Centred right-to-left lines, wrapped on spaces to fit max_w. Returns the y under it."""
    words, lines, line = text.split(" "), [], ""
    for wd in words:
        trial = (line + " " + wd).strip()
        if draw.textlength(trial, font=font, direction="rtl", language="ar") <= max_w or not line:
            line = trial
        else:
            lines.append(line)
            line = wd
    lines.append(line)
    asc, desc = font.getmetrics()
    step = round((asc + desc) * 1.12)
    for ln in lines:
        lw = draw.textlength(ln, font=font, direction="rtl", language="ar")
        draw.text(((W - lw) / 2, y), ln, font=font, fill=fill, direction="rtl", language="ar")
        y += step
    return y


def frame(capture, art, sky, dark, head, sub):
    img = background(art, sky).convert("RGBA")
    # A soft wash of the sky's own tone behind the words, so they read over clouds and stars
    # without a visible box.
    top = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    grad = np.zeros((H, W), np.float32)
    ys = np.arange(H, dtype=np.float32)
    grad[:] = np.clip(1 - ys / 760, 0, 1)[:, None] ** 1.6 * (0.30 if dark else 0.22)
    tone = (8, 12, 24) if dark else (255, 247, 235)
    top = Image.new("RGBA", (W, H), tone + (0,))
    top.putalpha(Image.fromarray((grad * 255).astype(np.uint8)))
    img = Image.alpha_composite(img, top)

    draw = ImageDraw.Draw(img)
    hfont = ImageFont.truetype(os.path.join(FONTS, "BalooBhaijaan2-ExtraBold.ttf"), 104,
                               layout_engine=ImageFont.Layout.RAQM)
    sfont = ImageFont.truetype(os.path.join(FONTS, "IBMPlexSansArabic-Medium.ttf"), 56,
                               layout_engine=ImageFont.Layout.RAQM)
    ink = CREAM if dark else INK
    soft = (CREAM + (225,)) if dark else (INK + (205,))
    y = text_block(draw, head, hfont, 150, ink, W - 140)
    text_block(draw, sub, sfont, y + 6, soft, W - 220)

    ph = phone(capture, dark)
    x = (W - ph.width) // 2
    sh, pad = shadow(ph.size, round(PHONE_W * 0.118) + BEZEL)
    shade = Image.new("RGBA", sh.size, (6, 8, 14, 0))
    shade.putalpha(sh)
    img.alpha_composite(shade, (x - pad, PHONE_TOP - pad + 34))
    img.alpha_composite(ph, (x, PHONE_TOP))
    return img.convert("RGB")


def main(shots, out):
    os.makedirs(out, exist_ok=True)
    for i, (cap, art, sky, dark, head, sub) in enumerate(FRAMES, 1):
        # "<screen>+ship" captures show the app as it ships (no lock until it is granted).
        path = os.path.join(shots, cap + "+ship.png")
        if not os.path.exists(path):
            path = os.path.join(shots, cap + ".png")
            if not os.path.exists(path):
                print("missing", cap)
                continue
            print("note:", cap, "is a design-review capture (lock shown); capture", cap + "+ship for the store")
        frame(path, art, sky, dark, head, sub).save(os.path.join(out, f"{i:02d}-{cap}.png"), optimize=True)
        print("wrote", cap)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
