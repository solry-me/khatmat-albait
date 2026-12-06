#!/usr/bin/env python3
"""Builds App Store screenshots (1290x2796) from simulator captures.

Usage: python3 -I design/appstore/compose.py <shots-dir> <out-dir>
Renders HTML with headless Chrome in Docker (zenika/alpine-chrome), using the app's Amiri fonts.
Headlines are in Copy-style neutral Arabic; Hamza proofreads them like the app text.
"""
import os, shutil, subprocess, sys

FRAMES = [
    # (screenshot, headline, subline, sky)
    ("home", "وِردك اليومي\nبعد كل صلاة", "٢٠ صفحة يوميًا = ختمة في رمضان", "afternoon"),
    ("circle", "اختموا القرآن\nمعًا كعائلة", "الأجزاء الثلاثون موزّعة بينكم", "dusk"),
    ("reader", "مصحف المدينة\nصفحة بصفحة", "الرسم العثماني، بلا إعلانات", "day"),
    ("lastten", "العشر الأواخر", "لعلّها ليلة القدر", "night"),
    ("completion", "تمّ وِرد اليوم", "عادة تبقى بعد رمضان", "dawn"),
]

SKIES = {
    "night": "#3A2F63,#22214A,#14152F,#0D0E22",
    "dawn": "#F0A36A,#B66C86,#4B3E78,#1E1D42",
    "day": "#F2D3A5,#9DB3CF,#5C7FAE,#34558A",
    "afternoon": "#E89A5B,#B9677A,#4B3E78,#1E1D42",
    "dusk": "#D9794F,#8A4A6E,#3A2C5E,#17173A",
}

TEMPLATE = """<!doctype html><html dir="rtl"><head><meta charset="utf-8"><style>
@font-face{{font-family:Amiri;src:url(Amiri-Bold.ttf)}}
@font-face{{font-family:AmiriR;src:url(Amiri-Regular.ttf)}}
html,body{{margin:0;width:1290px;height:2796px;overflow:hidden}}
body{{background:radial-gradient(130% 70% at 50% 108%,{c0} 0%,{c1} 32%,{c2} 64%,{c3} 100%);
  display:flex;flex-direction:column;align-items:center;font-family:Amiri}}
h1{{color:#FFF8EE;font-size:132px;line-height:1.18;margin:170px 60px 0;text-align:center;white-space:pre-line}}
p{{color:#FFE2B8;font-family:AmiriR;font-size:62px;margin:26px 0 0}}
.dev{{margin-top:90px;width:1000px;height:2174px;border-radius:120px;overflow:hidden;
  box-shadow:0 0 0 18px #0E0F20,0 60px 140px rgba(0,0,0,.45)}}
.dev img{{width:100%;height:100%;object-fit:cover;object-position:top}}
</style></head><body><h1>{h}</h1><p>{s}</p><div class="dev"><img src="{img}"></div></body></html>"""


def main(shots, out):
    work = "/tmp/appstore-compose"
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    os.makedirs(out, exist_ok=True)
    fonts = os.path.join(os.path.dirname(__file__), "..", "..", "App", "Resources", "Fonts")
    for f in ("Amiri-Bold.ttf", "Amiri-Regular.ttf"):
        shutil.copy(os.path.join(fonts, f), work)
    for i, (shot, head, sub, sky) in enumerate(FRAMES, 1):
        src = os.path.join(shots, shot + ".png")
        if not os.path.exists(src):
            print("skip", shot)
            continue
        shutil.copy(src, os.path.join(work, shot + ".png"))
        c = SKIES[sky].split(",")
        html = TEMPLATE.format(c0=c[0], c1=c[1], c2=c[2], c3=c[3], h=head, s=sub, img=shot + ".png")
        name = f"{i:02d}-{shot}"
        with open(os.path.join(work, name + ".html"), "w", encoding="utf-8") as fh:
            fh.write(html)
        subprocess.run(["docker", "run", "--rm", "-v", f"{work}:/m", "zenika/alpine-chrome", "--no-sandbox",
                        "--hide-scrollbars", f"--screenshot=/m/{name}.png", "--window-size=1290,2796",
                        f"file:///m/{name}.html"], check=True, capture_output=True)
        shutil.copy(os.path.join(work, name + ".png"), os.path.join(out, name + ".png"))
        print("wrote", name)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
