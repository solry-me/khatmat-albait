#!/usr/bin/env python3
"""Checks the night theme's text and marks (App/Design/Theme.swift) against the contrast each needs on the page and
on a plain card. Clear cards over a painting aren't covered: those are measured on real screens (design/DARK.md).

    python3 -I scripts/contrast.py
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
s = open(os.path.join(ROOT, 'App', 'Design', 'Theme.swift')).read()
D={k:v for k,v in re.findall(r'static let (\w+) = Color\(light: 0x[0-9A-F]{6}(?:, [\d.]+)?, dark: 0x([0-9A-F]{6})',s)}
D['night']='0B0A0A'; D['plainCard']='1E1B1A'; D['onAccent']='141414'
def L(h):
    c=[int(h[i:i+2],16)/255 for i in (0,2,4)]; c=[x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]; return .2126*c[0]+.7152*c[1]+.0722*c[2]
def R(a,b): x,y=sorted((L(D[a]),L(D[b])),reverse=True); return (x+.05)/(y+.05)
bad=0
for fg,bgs,need in [('ink',['night','plainCard','control'],7),('ink2',['night','plainCard','control'],4.5),('ink3',['night','plainCard'],4.5),('inkSoft',['night'],4.5),('placeholder',['plainCard'],4.5),('redInk',['plainCard'],4.5),('red',['plainCard','night'],4.5),('amber',['night','plainCard'],4.5),('lilacInk',['plainCard'],4.5),('palmDeep',['plainCard'],3),('progressTrack',['plainCard','night'],3),('controlEdge',['plainCard'],3),('onAccent',['saffron','palm','lilacButton'],4.5),('ink',['saffronSoft','palmSoft','palmFill'],4.5),('ink2',['palmFill'],4.5),('palmDeep',['palmFill'],3),('saffronOnTeal',['teal'],3),('plainCard',['night'],1.1),('control',['plainCard'],1.25)]:
    for bg in bgs:
        r=R(fg,bg); ok=r>=need; bad+=not ok; print(f"{'ok ' if ok else 'LOW'} {fg:14} on {bg:12} {r:5.2f} (needs {need})")
print('low:',bad)
sys.exit(1 if bad else 0)
