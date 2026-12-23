#!/usr/bin/env python3
"""Cuts the invitation page's pictures (docs/join.html) out of the app's house, its door open: the Asr house by day,
and at Isha with the lamp lit, which is also the picture WhatsApp shows with the link. Run it again after the house
changes. The shape is the one link previews want (1.9:1), and each file stays near 50 KB for a phone on mobile data.

    python3 scripts/build_join_art.py
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "Illustrations")

for hour, name in (("asr", "join-day"), ("isha", "join-night")):
    scene = f"scene-house-{hour}-open"
    with Image.open(os.path.join(ART, f"{scene}.imageset", f"{scene}.jpg")) as im:
        out = os.path.join(ROOT, "docs", f"{name}.jpg")
        im.convert("RGB").crop((0, 392, 1024, 930)).save(out, quality=72, optimize=True, progressive=True)
        print(os.path.relpath(out, ROOT), os.path.getsize(out) // 1024, "KB")
