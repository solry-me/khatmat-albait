#!/usr/bin/env python3
"""Builds App Store screenshots (1290x2796) from simulator captures.

Usage: python3 -I design/appstore/compose.py <shots-dir> <out-dir>
Renders HTML with headless Chrome in Docker (zenika/alpine-chrome), using the app's Amiri fonts.
Headlines are in Copy-style neutral Arabic; Hamza proofreads them like the app text.
"""
import os, shutil, subprocess, sys

FRAMES = [
    # (screenshot, headline, subline)
    ("home", "وِردك اليومي\nبعد كل صلاة", "٤ صفحات بعد كل صلاة ≈ ختمة في رمضان"),
    ("circle", "بيت العائلة يضيء\nجزءًا جزءًا", "الأجزاء الثلاثون موزّعة بينكم"),
    ("completion", "تمّ وِرد اليوم\nوانفتح الباب", "عادة تبقى بعد رمضان"),
    ("lastten", "العشر الأواخر", "لعلّها ليلة القدر"),
    ("reader", "مصحف المدينة\nصفحة بصفحة", "الرسم العثماني، بلا إعلانات"),
    ("onboarding-goal", "هدفك لرمضان\nبخطة واضحة", "ختمة، ختمتان، أو وِرد ثابت"),
]

TEMPLATE = """<!doctype html><html dir="rtl"><head><meta charset="utf-8"><style>
@font-face{{font-family:Alex;src:url(Alexandria-ExtraBold.ttf)}}
@font-face{{font-family:Plex;src:url(IBMPlexSansArabic-Medium.ttf)}}
html,body{{margin:0;width:1290px;height:2796px;overflow:hidden}}
body{{background:#F3E9D7;display:flex;flex-direction:column;align-items:center;font-family:Alex;position:relative}}
.sadu{{position:absolute;top:0;left:0;right:0;height:34px;background:
 linear-gradient(135deg,#A8392B 25%,transparent 25%) 0 0/34px 34px,
 linear-gradient(225deg,#A8392B 25%,transparent 25%) 0 0/34px 34px,#F6EBD6}}
h1{{color:#2B211A;font-size:124px;line-height:1.2;margin:200px 70px 0;text-align:center;white-space:pre-line}}
p{{font-family:Plex;color:#7A6A5C;font-size:56px;margin:28px 0 0}}
.tape{{display:inline-block;background:rgba(226,162,59,.88);color:#2B211A;font-family:Plex;font-size:44px;padding:10px 34px;transform:rotate(-3deg);margin-top:120px}}
.dev{{margin-top:80px;width:1010px;height:2196px;border-radius:118px;overflow:hidden;border:6px solid #2B211A;
  box-shadow:0 18px 0 #2B211A, 0 60px 120px rgba(60,40,20,.25);background:#2B211A}}
.dev img{{width:100%;height:100%;object-fit:cover;object-position:top}}
</style></head><body><div class="sadu"></div><h1>{h}</h1><p>{s}</p><div class="dev"><img src="{img}"></div></body></html>"""

def main(shots, out):
    work = "/tmp/appstore-compose"
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    os.makedirs(out, exist_ok=True)
    fonts = os.path.join(os.path.dirname(__file__), "..", "..", "App", "Resources", "Fonts")
    for f in ("Alexandria-ExtraBold.ttf", "IBMPlexSansArabic-Medium.ttf"):
        shutil.copy(os.path.join(fonts, f), work)
    for i, (shot, head, sub) in enumerate(FRAMES, 1):
        src = os.path.join(shots, shot + ".png")
        if not os.path.exists(src):
            print("skip", shot)
            continue
        shutil.copy(src, os.path.join(work, shot + ".png"))
        html = TEMPLATE.format(h=head, s=sub, img=shot + ".png")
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
