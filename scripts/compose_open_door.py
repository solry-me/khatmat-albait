"""Home's house with its main door open (v14), for when today's reading is done.

gpt-image painted the open door into each prayer frame (design/illustrations/gpt-brief-v14-open-door.md),
but the leaf came out a different shape in each, which would ghost as the frames crossfade. So one
door is used everywhere: the Asr edit's leaf, recoloured into each frame's light with a fit on the
closed door's planks (the same wood in every frame), and the doorway's painted shading mapped to
that hour's palette: a lamp-lit room in that hour's warmth by day (not a dark hole: the
open door is a welcome), the vents' amber at night. Only the doorway changes (plus
the faint light it throws on the ground at Isha), so the open frames blend with the closed ones.

Inputs: gpt/v10/aligned/house-*.png and gpt/v14/raw/house-{asr,isha}-open-aligned.png (the raw
edits lined up with scripts/align_pair.py). Output: gpt/v14/house-*-open.png, which
build_illustrations.py turns into the scene-house-*-open imagesets.
"""
import numpy as np
from PIL import Image, ImageFilter
import os
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R=os.path.join(ROOT,"design/illustrations/gpt/v10/aligned")
V=os.path.join(ROOT,"design/illustrations/gpt/v14")
def load(p): return np.asarray(Image.open(p).convert("RGB")).astype(float)
def feather(m,r): return np.asarray(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(float)/255
asr_c=load(f"{R}/house-asr.png"); asr_o=load(os.path.join(V,"raw/house-asr-open-aligned.png"))
H,W=asr_c.shape[:2]
yy,xx=np.mgrid[0:H,0:W]
X0,X1,Y0,Y1=252,364,678,891          # the doorway under the lintel
rect=((xx>=X0)&(xx<X1)&(yy>=Y0)&(yy<Y1)).astype(float)
mask=feather(rect,0.8)
r,g,b=asr_o[...,0],asr_o[...,1],asr_o[...,2]
leaf=((xx<275)&((r-b)>45)&(rect>0)).astype(float)
leaf=np.asarray(Image.fromarray((leaf*255).astype(np.uint8)).filter(ImageFilter.MedianFilter(3))).astype(float)/255
leaf=feather(leaf,0.7)
interior=np.clip(rect-leaf,0,1)
L=0.3*r+0.59*g+0.11*b
sel=(interior>0.9)
lo,hi=np.percentile(L[sel],3),np.percentile(L[sel],99.5)
t=np.clip((L-lo)/(hi-lo),0,1)
# soften the painted swirl a little but keep texture
t=0.75*t+0.25*feather(t,6)
PAL={ # (shadow, glow, gamma)
 "fajr":   ((60,36,30),(226,150,84),1.2),
 "dhuhr":  ((62,38,24),(232,156,76),1.2),
 "asr":    ((62,38,22),(234,152,70),1.2),
 "maghrib":((60,34,20),(234,144,64),1.2),
 "isha":   ((58,34,18),(206,140,78),1.15),
}
# wood pixels of the closed door, same planks in every frame
wood=((xx>=258)&(xx<360)&(yy>=690)&(yy<884))
for f,(lo_c,hi_c,gam) in PAL.items():
    fc=load(f"{R}/house-{f}.png")
    maps=[]
    for c in range(3):
        A=np.vstack([asr_c[...,c][wood],np.ones(wood.sum())]).T
        maps.append(np.linalg.lstsq(A,fc[...,c][wood],rcond=None)[0])
    leafpx=np.stack([asr_o[...,c]*maps[c][0]+maps[c][1] for c in range(3)],-1)
    lo_a,hi_a=np.array(lo_c,float),np.array(hi_c,float)
    inner=lo_a+(hi_a-lo_a)*(t[...,None]**gam)
    door=leafpx*leaf[...,None]+inner*(1-leaf[...,None])
    out=fc*(1-mask[...,None])+door*mask[...,None]
    if f=="isha":
        g=load(os.path.join(V,"raw/house-isha-open-aligned.png"))
        wm=np.zeros((H,W)); wm[891:975,240:378]=1
        wm=feather(wm,9); wm[:890]=0
        out=out*(1-wm[...,None])+np.maximum(out,g)*wm[...,None]
    Image.fromarray(np.clip(out,0,255).astype(np.uint8)).save(os.path.join(V,f"house-{f}-open.png"))
