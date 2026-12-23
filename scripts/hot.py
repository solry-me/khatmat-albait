#!/usr/bin/env python3
"""Shortens a profile from the smoothness run (scripts/ci-smooth.sh, made by macOS's `sample`): the main thread's
tree, only the lines with at least MIN samples (60 unless given), then the functions with the most time of their own.

    python3 -I scripts/hot.py smooth/theme.txt [MIN]
"""
import collections
import re
import sys

L=open(sys.argv[1],errors='replace').read().split('\n'); m=int(sys.argv[2]) if len(sys.argv)>2 else 60
i=next((k for k,l in enumerate(L) if 'Thread_' in l),None); rows=[]
if i is None: sys.exit('no threads in this profile: the app had already closed when it was read')
for l in L[i:]:
    r=re.match(r'^([ +!:|]*)(\d+) (.*)$',l)
    if not r: break
    if 'Thread_' in l and rows: break
    rows.append((len(r[1]),int(r[2]),r[3]))
last=-1
for d,n,t in rows:
    if n>=m:
        t=re.sub(r'\s+\(in ([^)]*)\).*',r'  [\1]',t); print(' '*(d//2)+str(n),t[:170])
own=collections.Counter()
for k,(d,n,t) in enumerate(rows):
    c=0
    for d2,n2,_ in rows[k+1:]:
        if d2<=d: break
        if d2==d+2: c+=n2
    own[re.sub(r'\s+\(in ([^)]*)\).*',r'  [\1]',t)[:140]]+=n-c
print('-- own time'); [print(v,k) for k,v in own.most_common(28)]
