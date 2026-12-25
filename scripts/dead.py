#!/usr/bin/env python3
"""Lists words (Copy), types, theme values and pictures the app no longer uses. A name is only searched for, so
look before removing one: entry points (the app, widgets, extensions, shortcuts) are always listed.

    python3 -I scripts/dead.py
"""
import collections
import glob
import os
import re

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
files=[f for d in ('App','Shared','Extensions','Widgets') for f in glob.glob(R+d+'/**/*.swift',recursive=True)]
src={f:open(f).read() for f in files}
allsrc='\n'.join(src.values())
def strip(t): return re.sub(r'//.*','',t)
code=strip(allsrc)
copy=strip(src[R+'App/Copy/Copy.swift'])
# Every word counted once: searching all of the code again for each name took 16 seconds.
times=collections.Counter(re.findall(r'\w+',code)); made=collections.Counter(re.findall(r'static (?:let|func|var) (\w+)',code))
print('== Copy members used nowhere')
for m in sorted(set(re.findall(r'static (?:let|func|var) (\w+)',copy))):
    if times[m]<=made[m]: print(' ',m)
print('== types used nowhere')
for f,t in src.items():
    for m in re.findall(r'(?:struct|enum|class) (\w+)',strip(t)):
        if times[m]==1: print(' ',m,os.path.basename(f))
print('== static members (Palette, Art, Metrics, Typo) used nowhere')
theme=strip(src[R+'App/Design/Theme.swift'])
# By their full name: a colour called `line` or `sheet` hides behind every other use of the word.
for enum,body in re.findall(r'^enum (Palette|Art|Metrics|Typo) \{(.*?)^\}',theme,re.S|re.M):
    for m in sorted(set(re.findall(r'static (?:let|func|var) (\w+)',body))):
        if not re.search(rf'\b{enum}\.{m}\b',code) and len(re.findall(rf'\b{m}\b',body))==1: print(' ',enum+'.'+m)
print('== assets never named')
for d in sorted(glob.glob(R+'App/Resources/Assets.xcassets/Illustrations/*.imageset')):
    n=os.path.basename(d)[:-9]
    dyn=['scene-house-','scene-majlis-','avatar-','window-dark-']      # their names are put together
    if any(n.startswith(x) for x in dyn): continue
    if f'"{n}"' not in allsrc: print(' ',n, sum(os.path.getsize(os.path.join(d,x)) for x in os.listdir(d))//1024,'KB')
