#!/usr/bin/env python3
"""SUPERSEDED by compose_v4.py (17 Dec 2026: Liquid Glass over the app's paintings; this one's copy
still describes the retired window wall). Kept for reference.

Builds App Store screenshots (1290x2796) from simulator captures, v3 «ختمة البيت».

The six frames read as one panorama: the sky runs from dawn to night across them (the same
colours as the app's time-of-day screens), with one Najdi roofline along the bottom. Each frame
has a headline in the sky, the phone with a crisp ink edge and hard shadow, and a sticker icon.

Usage: python3 -I design/appstore/compose.py <shots-dir> <out-dir>
Renders HTML with headless Chrome in Docker (zenika/alpine-chrome) using the app's fonts.
Headlines reuse the app's own wording where possible; the owner proofreads them like the app text.
"""
import os, shutil, subprocess, sys

import numpy as np
from PIL import Image, ImageDraw

W, H = 1290, 2796
WALL_TOP = 2330          # the roofline's base (merlons rise above it)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
ICONS = os.path.join(ROOT, "design", "illustrations", "gpt")

# Sky stops (top -> horizon) and the wall colour for each phase: same values as SkyPhase in
# App/Circle/House.swift.
PHASES = {
    "dawn":   (["#2F40A1", "#7269CD", "#CE88C3", "#F6A99A"], "#7C7EAA", True),
    "day":    (["#8FBAF5", "#B1CCF8", "#DCE6F4"], "#EDB676", False),
    "golden": (["#F5B862", "#FECD82", "#FFE2AA"], "#E89E4A", False),
    "sunset": (["#4C0280", "#A50F91", "#EB376E", "#FC7A4A"], "#E5813A", True),
    "night":  (["#0E1428", "#151C36", "#222B4D"], "#6E4C3A", True),
}

FRAMES = [
    # (screenshot, phase, headline, subline, sticker)
    ("home-dawn", "dawn", "قرآنك كل يوم\nبعد كل صلاة", "خطة على قدرك، وتذكير لطيف بعد كل صلاة", "icon-bell"),
    ("reader", "day", "مصحف واضح\nصفحة بصفحة", "الرسم العثماني، بلا إعلانات", "icon-mushaf"),
    ("circle", "golden", "ختمة البيت\nكل جزء نافذة", "نوزّع الأجزاء الثلاثين بينكم، وتضيء نافذة مع كل جزء", "icon-house"),
    ("completion", "sunset", "تمّت قراءة اليوم\nوانفتح الباب", "عادة تبقى بعد رمضان", "icon-door"),
    ("circle-night", "night", "البيت يضيء\nجزءًا جزءًا", "يرى أهل البيت الأجزاء وإنجاز قراءة اليوم فقط", "icon-lantern"),
    ("lastten", "night", "العشر الأواخر", "لعلّها ليلة القدر", "icon-crescent"),
]
FOOTNOTE = "المصحف والتذكير والحلقة مجانية. وبلس اشتراك اختياري للأدوات."


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def column_stack(stops, height):
    """Vertical gradient through the stops, top to WALL_TOP, as (height, 3)."""
    cols = np.stack([rgb(s) for s in stops])
    pos = np.linspace(0, WALL_TOP, len(cols))
    y = np.arange(height, dtype=np.float32)
    return np.stack([np.interp(y, pos, cols[:, c]) for c in range(3)], axis=1)


def smoothstep(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def panorama():
    """The whole strip: sky blending from frame to frame, stars where it's dark, the wall.
    Laid out right to left (frame 1 at the right), as the Arabic App Store scrolls."""
    n = len(FRAMES)
    order = list(reversed(FRAMES))
    total = W * n
    skies = [column_stack(PHASES[f[1]][0], H) for f in order]
    walls = [rgb(PHASES[f[1]][1]) for f in order]
    dark = [1.0 if PHASES[f[1]][2] else 0.0 for f in order]

    x = np.arange(total, dtype=np.float32)
    f = x / W - 0.5                       # frame centres at integers
    i0 = np.clip(np.floor(f).astype(int), 0, n - 1)
    i1 = np.clip(i0 + 1, 0, n - 1)
    # Each frame keeps its own sky through the middle; the blend happens around the seams.
    t = smoothstep((f - np.floor(f) - 0.25) / 0.5)
    t = np.where(f < 0, 0, np.where(f > n - 1, 0, t))

    sky = np.stack(skies)                 # (n, H, 3)
    img = (sky[i0].transpose(1, 0, 2) * (1 - t)[None, :, None] + sky[i1].transpose(1, 0, 2) * t[None, :, None])
    darkness = np.array(dark)[i0] * (1 - t) + np.array(dark)[i1] * t
    wall = np.stack(walls)[i0] * (1 - t)[:, None] + np.stack(walls)[i1] * t[:, None]
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")

    d = ImageDraw.Draw(im, "RGBA")
    rng = np.random.default_rng(7)
    for _ in range(int(total * 0.05)):
        sx, sy = rng.uniform(0, total), rng.uniform(0, WALL_TOP - 120)
        a = darkness[int(sx)] * (1 - sy / WALL_TOP) ** 0.6
        if a < 0.2:
            continue
        r = rng.choice([2, 2, 3, 3, 4, 6])
        d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(255, 250, 235, int(230 * a)))
        if r >= 4:
            d.ellipse([sx - r * 3, sy - r * 3, sx + r * 3, sy + r * 3], fill=(255, 250, 235, int(30 * a)))

    # Day clouds: flat stickers with an ink outline.
    for fi, fr in enumerate(order):
        if fr[1] not in ("day", "golden"):
            continue
        for cx, cy, s in ((0.12, 0.27, 1.0), (0.9, 0.31, 0.75)):
            ox, oy, w = fi * W + cx * W, cy * H, 210 * s
            h = w * 0.48
            parts = [("rr", [ox, oy + h * 0.45, ox + w, oy + h]),
                     ("el", [ox + w * 0.16, oy + h * 0.18, ox + w * 0.16 + h * 0.62, oy + h * 0.8]),
                     ("el", [ox + w * 0.4, oy, ox + w * 0.4 + h * 0.82, oy + h * 0.82])]
            for kind, box in parts:   # outline pass, then fill pass, so inner seams vanish
                grow = [box[0] - 6, box[1] - 6, box[2] + 6, box[3] + 6]
                if kind == "rr":
                    d.rounded_rectangle(grow, radius=h * 0.27, fill=(20, 20, 20, 255))
                else:
                    d.ellipse(grow, fill=(20, 20, 20, 255))
            for kind, box in parts:
                if kind == "rr":
                    d.rounded_rectangle(box, radius=h * 0.24, fill=(255, 255, 255, 245))
                else:
                    d.ellipse(box, fill=(255, 255, 255, 245))

    # The wall and its stepped Najdi merlons, one continuous roofline.
    m = W / 6.5
    rise, step = 84, 28
    sil = [(0, WALL_TOP)]
    k = 0
    while k * m < total:
        x0, x1 = k * m + m * 0.12, (k + 1) * m - m * 0.12
        dd = (x1 - x0) * 0.17
        sil += [(x0, WALL_TOP), (x0, WALL_TOP - step), (x0 + dd, WALL_TOP - step), (x0 + dd, WALL_TOP - 2 * step),
                (x0 + 2 * dd, WALL_TOP - 2 * step), (x0 + 2 * dd, WALL_TOP - rise), (x1 - 2 * dd, WALL_TOP - rise),
                (x1 - 2 * dd, WALL_TOP - 2 * step), (x1 - dd, WALL_TOP - 2 * step), (x1 - dd, WALL_TOP - step),
                (x1, WALL_TOP - step), (x1, WALL_TOP)]
        k += 1
    sil.append((total, WALL_TOP))
    wall_arr = np.array(im, dtype=np.float32)
    # Fill: per-column wall colour below the silhouette.
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).polygon(sil + [(total, H), (0, H)], fill=255)
    wall_img = np.broadcast_to(wall[None, :, :], (H, total, 3))
    mk = np.array(mask, dtype=np.float32)[..., None] / 255
    wall_arr = wall_arr * (1 - mk) + wall_img * mk
    im = Image.fromarray(np.clip(wall_arr, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im, "RGBA")
    d.line(sil, fill=(20, 20, 20, 255), width=7, joint="curve")
    # Triangular vents along the band under the roof.
    for vx in np.arange(W * 0.08, total, W / 3.2):
        for dx, dy in ((0, -0.9), (-1, 0.75), (1, 0.75)):
            s = 20
            cx, cy = vx + dx * s * 1.15, WALL_TOP + 90 + dy * s
            d.polygon([(cx - s / 2, cy + s / 2), (cx, cy - s / 2), (cx + s / 2, cy + s / 2)], fill=(20, 20, 20, 200))
    return im


def sticker_with_shadow(src, dst, size=240, drop=10):
    """The sticker with a hard ink shadow baked in (CSS filters stall headless Chrome)."""
    im = Image.open(src).convert("RGBA")
    im.thumbnail((size, size), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size + drop), (0, 0, 0, 0))
    ox = (size - im.width) // 2
    shadow = Image.new("RGBA", im.size, (20, 20, 20, 230))
    shadow.putalpha(im.getchannel("A").point(lambda a: int(a * 0.9)))
    canvas.alpha_composite(shadow, (ox, drop))
    canvas.alpha_composite(im, (ox, 0))
    canvas.save(dst)


TEMPLATE = """<!doctype html><html dir="rtl"><head><meta charset="utf-8"><style>
@font-face{{font-family:Alex;src:url(Alexandria-ExtraBold.ttf)}}
@font-face{{font-family:Plex;src:url(IBMPlexSansArabic-Medium.ttf)}}
html,body{{margin:0;width:{W}px;height:{H}px;overflow:hidden}}
body{{background:url({bg}) no-repeat 0 0/{W}px {H}px;display:flex;flex-direction:column;align-items:center;font-family:Alex;position:relative}}
h1{{color:{ink};font-size:118px;line-height:1.18;margin:190px 60px 0;text-align:center;white-space:pre-line}}
p{{font-family:Plex;color:{ink2};font-size:50px;line-height:1.35;margin:26px 110px 0;text-align:center}}
.dev{{position:absolute;top:760px;left:50%;transform:translateX(-50%);width:930px;height:{devh}px;border-radius:112px;overflow:hidden;
  border:8px solid #141414;box-shadow:0 26px 0 #141414;background:#141414}}
.dev img{{width:100%;height:100%;object-fit:cover;object-position:top}}
.st{{position:absolute;top:640px;{side}:70px;width:240px;height:250px;transform:rotate({rot}deg)
}}
.foot{{position:absolute;bottom:34px;left:0;right:0;text-align:center;font-family:Plex;font-size:30px;color:#FFF6E3;opacity:.85}}
</style></head><body><h1>{h}</h1><p>{s}</p><div class="dev"><img src="{img}"></div>
<img class="st" src="{st}">{foot}</body></html>"""


def main(shots, out):
    work = "/tmp/appstore-compose"
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    os.chmod(work, 0o777)                 # Chrome in the container writes its screenshot here
    os.makedirs(out, exist_ok=True)
    fonts = os.path.join(ROOT, "App", "Resources", "Fonts")
    for f in ("Alexandria-ExtraBold.ttf", "IBMPlexSansArabic-Medium.ttf"):
        shutil.copy(os.path.join(fonts, f), work)

    pano = panorama()
    pano.save(os.path.join(work, "panorama.png"))
    for i, (shot, phase, head, sub, sticker) in enumerate(FRAMES):
        src = os.path.join(shots, shot + ".png")
        name = f"{i + 1:02d}-{shot}"
        if not os.path.exists(src):
            print("skip", shot)
            continue
        bg = f"bg-{i}.png"
        slot = len(FRAMES) - 1 - i
        pano.crop((slot * W, 0, (slot + 1) * W, H)).save(os.path.join(work, bg))
        shutil.copy(src, os.path.join(work, shot + ".png"))
        sticker_with_shadow(os.path.join(ICONS, sticker + ".png"), os.path.join(work, sticker + ".png"))
        sw, sh = Image.open(src).size
        dark = PHASES[phase][2]
        html = TEMPLATE.format(
            W=W, H=H, bg=bg, h=head, s=sub, img=shot + ".png", st=sticker + ".png",
            ink="#FFF6E3" if dark else "#141414", ink2="rgba(255,246,227,.82)" if dark else "rgba(20,20,20,.72)",
            devh=round(930 * sh / sw) if sw else 2022, side="left" if i % 2 == 0 else "right",
            rot=-8 if i % 2 == 0 else 8,
            foot=f'<div class="foot">{FOOTNOTE}</div>' if i == len(FRAMES) - 1 else "")
        with open(os.path.join(work, name + ".html"), "w", encoding="utf-8") as fh:
            fh.write(html)
        subprocess.run(["docker", "run", "--rm", "-v", f"{work}:/m", "zenika/alpine-chrome", "--no-sandbox",
                        "--hide-scrollbars", f"--screenshot=/m/{name}.png", f"--window-size={W},{H}",
                        f"file:///m/{name}.html"], check=True, capture_output=True)
        shutil.copy(os.path.join(work, name + ".png"), os.path.join(out, name + ".png"))
        print("wrote", name)
    # A contact sheet of the whole set, to judge the panorama.
    made = sorted(p for p in os.listdir(out) if p.endswith(".png") and p[:2].isdigit())
    if made:
        thumbs = [Image.open(os.path.join(out, p)).convert("RGB").resize((W // 4, H // 4)) for p in reversed(made)]
        sheet = Image.new("RGB", (W // 4 * len(thumbs), H // 4), "white")
        for k, t in enumerate(thumbs):
            sheet.paste(t, (k * W // 4, 0))
        sheet.save(os.path.join(out, "sheet.jpg"), quality=85)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
