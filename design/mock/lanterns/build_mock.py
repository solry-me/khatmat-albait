#!/usr/bin/env python3
"""Lantern concept mock (Gate 1 sample): four phone screens composed from the real gpt-image
sprites in design/illustrations/gpt/v7 plus real Arabic UI text, rendered by headless Chrome.

  python3 design/mock/lanterns/build_mock.py   -> design/mock/lanterns/out/board.png

Icons are Material Symbols Rounded (filled) as stand-ins for the app's SF Symbols.
"""
import json, os, shutil, subprocess, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../.."))
ART = os.path.join(REPO, "design/illustrations/gpt/v7")
AV = os.path.join(REPO, "design/illustrations/gpt")
FONTS = os.path.join(REPO, "App/Resources/Fonts")
WORK = os.path.join(HERE, "work")
OUT = os.path.join(HERE, "out")
S = 3  # pixel scale for pre-bent straps

os.makedirs(WORK, exist_ok=True); os.makedirs(OUT, exist_ok=True)
os.chmod(WORK, 0o777)


# ---------- art prep ----------
def sprite_meta(name):
    """Where the lantern body sits in its sprite: the first row where the alpha is wider than a chain."""
    im = Image.open(os.path.join(ART, name)).convert("RGBA")
    a = im.getchannel("A")
    w, h = im.size
    px = a.load()
    rows = []
    for y in range(h):
        xs = [x for x in range(0, w, 2) if px[x, y] > 40]
        rows.append((min(xs), max(xs)) if xs else None)
    filled = [i for i, r in enumerate(rows) if r]
    top, bottom = filled[0], filled[-1]
    body_top = next(i for i, r in enumerate(rows) if r and r[1] - r[0] > w * 0.035)
    widths = [r[1] - r[0] for r in rows if r]
    return dict(w=w, h=h, top=top / h, body_top=body_top / h, bottom=(bottom + 1) / h,
                body_w=max(widths) / w)


def straps():
    """Cut the three straps out of sadu-straps.png (each a band of opaque rows)."""
    im = Image.open(os.path.join(ART, "sadu-straps.png")).convert("RGBA")
    a = im.getchannel("A")
    w, h = im.size
    opaque = [sum(1 for x in range(0, w, 8) if a.getpixel((x, y)) > 128) > (w / 8) * 0.6 for y in range(h)]
    bands, start = [], None
    for y, o in enumerate(opaque + [False]):
        if o and start is None: start = y
        if not o and start is not None:
            if y - start > 12: bands.append((start, y))
            start = None
    out = []
    for i, (y0, y1) in enumerate(bands):
        # trim 3% each side (edges are often ragged)
        cut = im.crop((int(w * 0.03), y0, int(w * 0.97), y1))
        p = os.path.join(WORK, f"strap{i}.png"); cut.save(p); out.append(p)
    return out


def bend(src, width_pt, sag_pt, thick_pt, name):
    """Bend a straight strap into y(x) = sag*(1-((x-c)/c)^2) (pt), drawn with its centre line on y."""
    st = Image.open(src).convert("RGBA")
    W, T, G = int(width_pt * S), max(2, int(thick_pt * S)), int(sag_pt * S)
    # tile the strap along the length at its natural aspect so the weave keeps its proportions
    seg_w = max(1, int(st.width * T / st.height))
    seg = st.resize((seg_w, T), Image.LANCZOS)
    flat = Image.new("RGBA", (W, T))
    x = 0
    while x < W:
        flat.paste(seg, (x, 0)); x += seg_w
    out = Image.new("RGBA", (W, T + G + 2))
    c = W / 2
    for xx in range(W):
        dy = int(round(G * (1 - ((xx - c) / c) ** 2)))
        out.paste(flat.crop((xx, 0, xx + 1, T)), (xx, dy))
    p = os.path.join(WORK, name); out.save(p)
    return name


# ---------- geometry ----------
def strap_y(x, x0, width, edge_y, sag):
    c = x0 + width / 2
    return edge_y + sag * (1 - ((x - c) / (width / 2)) ** 2)


def lantern(meta, src, lit_src, cx, strap_line, body_h, chain, g, halo, strength, backlight, z=2):
    """HTML for one lantern hanging from the strap line at x=cx. Returns (html, body_top, body_bottom)."""
    frac = meta["bottom"] - meta["body_top"]
    H = body_h / frac
    W = H * meta["w"] / meta["h"]
    avail = (meta["body_top"] - meta["top"]) * H
    chain = min(chain, avail - 1)
    body_top = strap_line + chain
    img_top = body_top - meta["body_top"] * H
    clip_h = body_top + body_h - strap_line + 2
    bw = meta["body_w"] * W
    cy = body_top + body_h * 0.55
    parts = []
    if g > 0:
        r = 64 if body_h > 50 else 30
        parts.append(f'<div style="position:absolute;left:{cx-r}px;top:{cy-r}px;width:{2*r}px;height:{2*r}px;'
                     f'border-radius:50%;background:radial-gradient(circle,{halo} 0%,{halo}00 70%);'
                     f'opacity:{g*strength:.2f};z-index:1"></div>')
    elif backlight:
        r = 40 if body_h > 50 else 30
        parts.append(f'<div style="position:absolute;left:{cx-r}px;top:{cy-r}px;width:{2*r}px;height:{2*r}px;'
                     f'border-radius:50%;background:radial-gradient(circle,#4A5190 0%,#4A519000 70%);'
                     f'opacity:.35;z-index:1"></div>')
    lit = ""
    if g > 0:
        lit = (f'<img src="{lit_src}" style="position:absolute;left:0;top:{img_top-strap_line}px;width:{W}px;height:{H}px;'
               f'opacity:{min(1, 0.25 + 0.75 * g) if g < 1 else 1:.2f}">')
    parts.append(f'<div style="position:absolute;left:{cx-W/2}px;top:{strap_line}px;width:{W}px;height:{clip_h}px;overflow:hidden;z-index:{z}">'
                 f'<img src="{src}" style="position:absolute;left:0;top:{img_top-strap_line}px;width:{W}px;height:{H}px">{lit}</div>')
    return "".join(parts), body_top, body_top + body_h, bw


# ---------- page pieces ----------
INK = "#1F1A14"
LIGHT = dict(page="#F4EAD5", card="#FBF4E4", outline=INK, shadow=INK, text=INK, text2="#6B5E4E",
             raised="#FBF4E4", saffron="#E8A33A", sb=INK)
DARK = dict(page="#121327", card="#1D1F38", outline="#5A6091", shadow="#05060F", text="#F3E8D2", text2="#B8AE9B",
            raised="#272A47", saffron="#F0AE45", sb="#F3E8D2")


def icon(name, size, color, extra=""):
    return f'<span class="ms" style="font-size:{size}px;color:{color};{extra}">{name}</span>'


def card(x, y, w, h, t, r=26, inner="", extra=""):
    return (f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;height:{h}px;border-radius:{r}px;'
            f'background:{t["card"]};border:2px solid {t["outline"]};box-shadow:0 4px 0 {t["shadow"]};box-sizing:border-box;{extra}">{inner}</div>')


def button(label, t, w=None, h=56, size=19, r=18, extra=""):
    ws = f"width:{w}px;" if w else "padding:0 18px;"
    return (f'<div style="{ws}height:{h}px;border-radius:{r}px;background:{t["saffron"]};border:2px solid {INK};'
            f'box-shadow:0 4px 0 {INK};box-sizing:border-box;display:flex;align-items:center;justify-content:center;'
            f'font:700 {size}px Alexandria;color:{INK};{extra}">{label}</div>')


def status_bar(t, time):
    return (f'<div style="position:absolute;top:18px;right:34px;font:600 16px -apple-system,Helvetica;color:{t["sb"]};z-index:9">{time}</div>'
            f'<div style="position:absolute;top:20px;left:30px;display:flex;gap:6px;align-items:center;z-index:9">'
            f'{icon("signal_cellular_alt",17,t["sb"])}{icon("wifi",17,t["sb"])}{icon("battery_full",19,t["sb"],"transform:rotate(90deg)")}</div>')


def tab_bar(t, selected):
    tabs = [("home", "الرئيسية", "#E8A33A"), ("lock", "القفل", "#D9785F"), ("group", "العائلة", "#8FB08A")]
    unsel = t["text"]
    items = []
    for key, label, tint in tabs:
        on = key == selected
        col = INK if on else unsel
        bg = f"background:{tint};border:2px solid {INK};" if on else "border:2px solid transparent;"
        items.append(f'<div style="flex:1;display:flex;justify-content:center"><div style="width:88px;height:50px;border-radius:25px;{bg}'
                     f'box-sizing:border-box;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:1px">'
                     f'{icon(key,24,col)}<div style="font:600 12px IBMPlex;color:{col};line-height:1">{label}</div></div></div>')
    tray = (f'<div style="position:absolute;left:90px;top:776px;width:296px;height:64px;border-radius:32px;background:{t["card"]};'
            f'border:2px solid {t["outline"]};box-shadow:0 3px 0 {t["shadow"]};box-sizing:border-box;display:flex;align-items:center;'
            f'flex-direction:row-reverse;padding:0 4px;z-index:8;direction:ltr">{"".join(items)}</div>')
    book = (f'<div style="position:absolute;left:16px;top:776px;width:64px;height:64px;border-radius:50%;background:{t["raised"]};'
            f'border:2px solid {t["outline"]};box-shadow:0 3px 0 {t["shadow"]};box-sizing:border-box;display:flex;align-items:center;'
            f'justify-content:center;z-index:8">{icon("book",28,t["text"] if t is DARK else INK)}</div>')
    fade = f'<div style="position:absolute;left:0;right:0;top:740px;height:134px;background:linear-gradient({t["page"]}00,{t["page"]} 30%);z-index:7"></div>'
    home = f'<div style="position:absolute;left:136px;top:860px;width:130px;height:5px;border-radius:3px;background:{t["sb"]};z-index:9"></div>'
    return fade + tray + book + home


def phone(inner, t):
    return (f'<div class="phone" style="background:{t["page"]}">{inner}</div>')


# ---------- screens ----------
def home(phase, M, strap_home):
    night = phase == "night"
    t = DARK if night else LIGHT
    sky = "sky-night.png" if night else "sky-day.png"
    halo, strength = ("#FFC866", .9) if night else ("#FFB238", .55)
    head = "#F3E8D2" if night else INK
    names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
    xs = [346, 276, 201, 126, 56]
    kinds = ["a", "c", "a", "c", "a"]
    bodies = {"a": 86, "c": 74}
    chains = [20, 44, 28, 44, 20]
    if night:
        gs = [1, 1, 1, 0, 0.625]; pill = 4; pill_text = "بعد العشاء"; read, total = "١٥", "٢١"; time = "٩:١٢"
        greet = "مساء الخير، عبدالله"
    else:
        gs = [1, 0.44, 0, 0, 0]; pill = 1; pill_text = "بعد الظهر"; read, total = "٦", "٢١"; time = "١:٣٠"
        greet = "مساء الخير، عبدالله"
    h = [status_bar(t, time)]
    h.append(f'<img src="{sky}" style="position:absolute;left:0;top:0;width:402px;height:603px">')
    h.append(f'<div style="position:absolute;left:0;top:370px;width:402px;height:233px;background:linear-gradient({t["page"]}00,{t["page"]} 30%)"></div>')
    # header
    h.append(f'<div style="position:absolute;right:20px;top:64px;text-align:right">'
             f'<div style="font:500 15px IBMPlex;color:{head}">{greet}</div>'
             f'<div style="font:600 30px Alexandria;color:{head};margin-top:2px">الجمعة ١٢ رمضان</div></div>')
    chip_bg, chip_fg, chip_ol = (DARK["raised"], "#F3E8D2", "#5A6091") if night else ("#FBF4E4", INK, INK)
    h.append(f'<div style="position:absolute;left:16px;top:72px;display:flex;gap:8px;align-items:center;direction:ltr">'
             f'<div style="width:40px;height:40px;border-radius:50%;background:{chip_bg};border:2px solid {chip_ol};box-sizing:border-box;display:flex;align-items:center;justify-content:center">{icon("settings",19,chip_fg)}</div>'
             f'<div style="height:36px;border-radius:18px;background:{chip_bg};border:2px solid {chip_ol};box-sizing:border-box;display:flex;align-items:center;gap:4px;padding:0 12px 0 10px;direction:rtl">'
             f'{icon("local_fire_department",17,"#E8A33A")}<span style="font:700 14px IBMPlex;color:{chip_fg}">١١ يومًا</span></div></div>')
    # strap + lanterns
    h.append(f'<img src="{strap_home}" style="position:absolute;left:0;top:{142-5.5}px;width:402px;z-index:5">')
    for i in range(5):
        k = kinds[i]
        line = strap_y(xs[i], 0, 402, 142, 34)
        html, bt, bb, bw = lantern(M[k], f"lantern-{k}-unlit.png", f"lantern-{k}-lit.png", xs[i], line, bodies[k], chains[i], gs[i], halo, strength, night)
        h.append(html)
        if i == pill:
            h.append(f'<div style="position:absolute;left:{xs[i]-50}px;width:100px;top:{bb+5}px;display:flex;justify-content:center;z-index:6">'
                     f'<div style="height:24px;border-radius:12px;background:{t["saffron"]};border:1.5px solid {INK};box-sizing:border-box;padding:0 9px;'
                     f'font:700 13px IBMPlex;color:{INK};display:flex;align-items:center;white-space:nowrap">{pill_text}</div></div>')
        else:
            h.append(f'<div style="position:absolute;left:{xs[i]-40}px;width:80px;top:{bb+6}px;text-align:center;font:700 12px IBMPlex;color:{head};z-index:6">{names[i]}</div>')
    # reading sheet
    inner = (f'<div style="display:flex;justify-content:space-between;align-items:flex-start;padding:16px 18px 0">'
             f'<div style="display:flex;align-items:baseline;gap:8px"><span style="font:800 48px Alexandria;color:{t["text"]};line-height:1">{read}</span>'
             f'<span style="font:500 17px IBMPlex;color:{t["text2"]}">من {total} صفحة</span></div>'
             f'<div style="text-align:left;padding-top:4px"><div style="font:700 15px IBMPlex;color:{t["text"]}">سورة يوسف</div>'
             f'<div style="font:400 13px IBMPlex;color:{t["text2"]}">من الآية ٧٣</div></div></div>'
             f'<div style="position:absolute;left:14px;right:14px;bottom:18px">{button("متابعة القراءة", t)}</div>')
    h.append(card(16, 412, 370, 168, t, 26, inner))
    # family row
    lit_mini = (f'<div style="position:relative;width:28px;height:46px">'
                f'<img src="lantern-c-unlit.png" style="position:absolute;left:{14-46/(M["c"]["bottom"]-M["c"]["body_top"])*M["c"]["w"]/M["c"]["h"]/2}px;'
                f'top:{-M["c"]["body_top"]*46/(M["c"]["bottom"]-M["c"]["body_top"])}px;height:{46/(M["c"]["bottom"]-M["c"]["body_top"])}px">'
                f'<img src="lantern-c-lit.png" style="position:absolute;left:{14-46/(M["c"]["bottom"]-M["c"]["body_top"])*M["c"]["w"]/M["c"]["h"]/2}px;'
                f'top:{-M["c"]["body_top"]*46/(M["c"]["bottom"]-M["c"]["body_top"])}px;height:{46/(M["c"]["bottom"]-M["c"]["body_top"])}px;opacity:.55"></div>')
    inner = (f'<div style="display:flex;align-items:center;height:100%;padding:0 14px;gap:12px">'
             f'<div style="width:28px;height:46px;overflow:hidden;position:relative">{lit_mini}</div>'
             f'<div style="flex:1"><div style="font:700 16px IBMPlex;color:{t["text"]}">الجزء ١٣ للعائلة</div>'
             f'<div style="font:400 13px IBMPlex;color:{t["text2"]}">٨ من ٢٠ صفحة</div></div>'
             f'{icon("chevron_left",22,t["text"])}</div>')
    h.append(card(16, 596, 370, 72, t, 22, inner))
    h.append(tab_bar(t, "home"))
    return phone("".join(h), t)


FAMILY = [  # (juz range, avatar, name)
    (range(1, 6), "baba", "أبو خالد"), (range(6, 11), "mama", "أم خالد"), (range(11, 16), "son", "عبدالله"),
    (range(16, 21), "daughter", "سارة"), (range(21, 25), "jadd", "الجدّ"), (range(25, 29), "jaddah", "الجدّة"),
]
DONE = set(range(1, 6)) | {6, 7, 8, 9, 11, 12, 16, 17, 18}
PARTIAL = {10: .7, 13: .4, 19: .3, 21: .55}
AR = "٠١٢٣٤٥٦٧٨٩"


def ar(n): return "".join(AR[int(c)] for c in str(n))


def family(M, strap_fam):
    t = LIGHT
    h = [status_bar(t, "١:٣٠")]
    h.append(f'<div style="position:absolute;right:20px;top:62px;text-align:right">'
             f'<div style="display:flex;align-items:center;gap:6px"><span style="font:600 28px Alexandria;color:{INK}">عائلة أبو خالد</span>{icon("keyboard_arrow_down",22,INK)}</div>'
             f'<div style="font:500 15px IBMPlex;color:{t["text2"]};margin-top:-2px">١٤ من ٣٠ جزءًا</div></div>')
    h.append(f'<div style="position:absolute;left:16px;top:70px;width:40px;height:40px;border-radius:50%;background:#FBF4E4;border:2px solid {INK};box-sizing:border-box;display:flex;align-items:center;justify-content:center">{icon("person_add",20,INK)}</div>')
    cx0, cy0, cw, chh = 16, 132, 370, 574
    owner = {}
    for rng, av, nm in FAMILY:
        for j in rng: owner[j] = (av, nm)
    inner = [f'<img src="sky-night.png" style="position:absolute;left:-1px;top:-60px;width:372px;height:auto;min-height:640px;object-fit:cover">']
    centres_from_right = [42 + 57 * i for i in range(6)]
    for row in range(5):
        y0 = 14 + 96 * row
        inner.append(f'<img src="{strap_fam}" style="position:absolute;left:0;top:{y0-4}px;width:370px;z-index:5">')
        for col in range(6):
            j = row * 6 + col + 1
            cx = cw - centres_from_right[col]
            line = strap_y(cx, 0, cw, y0, 3)
            if j not in owner:
                bt = line + 11
                inner.append(f'<div style="position:absolute;left:{cx-18}px;top:{bt}px;width:36px;height:58px;border-radius:18px;border:1.5px dashed rgba(243,232,210,.6);box-sizing:border-box;display:flex;align-items:center;justify-content:center">{icon("add",15,"rgba(243,232,210,.75)")}</div>')
                bb = bt + 58
            else:
                g = 1 if j in DONE else PARTIAL.get(j, 0)
                html, bt, bb, bw = lantern(M["c"], "lantern-c-unlit.png", "lantern-c-lit.png", cx, line, 58, 11, g, "#FFC866", .9, True)
                inner.append(html)
            mine = j in range(11, 16)
            num_col = "#F0B860" if mine else "#F3E8D2"
            av = ""
            if j in owner:
                av = (f'<img src="avatar-{owner[j][0]}.png" style="width:18px;height:18px;border-radius:50%;border:1.5px solid #F3E8D2;'
                      f'box-sizing:border-box;object-fit:cover;background:#F3E8D2">')
            inner.append(f'<div style="position:absolute;left:{cx-28}px;width:56px;top:{bb+2}px;height:18px;display:flex;align-items:center;justify-content:center;gap:3px;z-index:6">'
                         f'<span style="font:800 13px Alexandria;color:{num_col}">{ar(j)}</span>{av}</div>')
    # my next juz panel
    inner.append(f'<div style="position:absolute;left:12px;right:12px;bottom:12px;height:64px;border-radius:18px;background:#FBF4E4;border:2px solid {INK};box-sizing:border-box;'
                 f'display:flex;align-items:center;padding:0 14px 0 10px;z-index:7"><div style="flex:1"><div style="font:700 18px Alexandria;color:{INK}">الجزء ١٣</div>'
                 f'<div style="font:400 13px IBMPlex;color:{LIGHT["text2"]}">سورة يوسف، ٨ من ٢٠ صفحة</div></div>{button("متابعة", t, h=44, size=16, r=14)}</div>')
    h.append(f'<div style="position:absolute;left:{cx0}px;top:{cy0}px;width:{cw}px;height:{chh}px;border-radius:28px;border:2px solid {INK};'
             f'box-shadow:0 4px 0 {INK};overflow:hidden;background:#1C1F3B">{"".join(inner)}</div>')
    h.append(f'<div style="position:absolute;right:20px;top:{cy0+chh+22}px;display:flex;align-items:center;gap:8px"><span style="font:600 20px Alexandria;color:{INK}">أهل الختمة</span>'
             f'<span style="font:700 13px IBMPlex;background:#FBF4E4;border:1.5px solid {INK};border-radius:10px;padding:0 8px;color:{INK}">٦</span></div>')
    h.append(tab_bar(t, "group"))
    return phone("".join(h), t)


def lock(M, strap_lock):
    t = LIGHT
    h = [status_bar(t, "٩:١٢")]
    h.append(f'<div style="position:absolute;right:20px;top:64px;text-align:right"><div style="font:600 28px Alexandria;color:{INK}">بعد قراءة اليوم</div>'
             f'<div style="font:400 15px IBMPlex;color:{t["text2"]}">تُفتح مع آخر صفحة</div></div>')
    inner = [f'<img src="sky-night.png" style="position:absolute;left:0;top:-40px;width:370px">']
    inner.append(f'<img src="{strap_lock}" style="position:absolute;left:0;top:{22-4.5}px;width:370px;z-index:5">')
    xs = [318, 254, 185, 116, 52]; kinds = ["a", "c", "a", "c", "a"]; bodies = {"a": 52, "c": 44}; chains = [12, 29, 17, 29, 12]
    gs = [1, 1, 1, 0, 0.625]
    for i in range(5):
        k = kinds[i]
        line = strap_y(xs[i], 0, 370, 22, 18)
        html, bt, bb, bw = lantern(M[k], f"lantern-{k}-unlit.png", f"lantern-{k}-lit.png", xs[i], line, bodies[k], chains[i], gs[i], "#FFC866", .9, True)
        inner.append(html)
    inner.append(f'<div style="position:absolute;right:16px;top:116px;height:26px;border-radius:13px;background:#FBF4E4;border:1.5px solid {INK};box-sizing:border-box;'
                 f'display:flex;align-items:center;gap:4px;padding:0 10px;z-index:6">{icon("lock",14,INK)}<span style="font:700 13px IBMPlex;color:{INK}">مقفلة</span></div>')
    apps = [("#4a4a4f", "photo_camera"), ("#56565b", "play_arrow"), ("#3d3d42", "music_note")]
    tiles = "".join(f'<div style="width:48px;height:48px;border-radius:12px;background:{c};display:flex;align-items:center;justify-content:center;'
                    f'opacity:.8">{icon(g,26,"#9a9a9a")}</div>' for c, g in apps)
    inner.append(f'<div style="position:absolute;left:0;right:0;top:150px;display:flex;justify-content:center;gap:12px;z-index:6">{tiles}</div>')
    inner.append(f'<div style="position:absolute;left:12px;right:12px;top:212px;height:76px;border-radius:18px;background:#FBF4E4;border:2px solid {INK};box-sizing:border-box;'
                 f'display:flex;align-items:center;padding:0 14px 0 12px;z-index:7"><div style="flex:1"><div style="font:700 20px IBMPlex;color:{INK}">باقي ٦ صفحات</div>'
                 f'<div style="font:400 14px IBMPlex;color:{t["text2"]}">من ٢١ صفحة</div></div>{button("متابعة القراءة", t, h=44, size=15, r=14)}</div>')
    h.append(f'<div style="position:absolute;left:16px;top:140px;width:370px;height:300px;border-radius:28px;border:2px solid {INK};box-shadow:0 4px 0 {INK};'
             f'overflow:hidden;background:#1C1F3B">{"".join(inner)}</div>')
    rows = [("#8DB2C6", "grid_view", "التطبيقات المختارة", "٣ تطبيقات، والمجاني حتى ٣", icon("chevron_left", 22, INK)),
            ("#E39C86", "timer", "فتح ٥ دقائق", "متبقٍّ اليوم: ٢ من ٣",
             f'<div style="height:32px;border-radius:16px;border:2px solid {INK};padding:0 14px;display:flex;align-items:center;font:700 14px IBMPlex;color:{INK}">فتح</div>'),
            ("#E8A33A", "wb_twilight", "بداية القفل", "كل يوم مع الفجر", icon("chevron_left", 22, INK)),
            ("#8FB08A", "back_hand", "بلا فتح مؤقت", "",
             f'<span style="font:700 11px IBMPlex;background:#E8A33A;border:1.5px solid {INK};border-radius:8px;padding:0 6px;color:{INK}">Plus</span>'
             f'<div style="width:51px;height:31px;border-radius:16px;background:#D9CDB4;position:relative;margin-right:8px"><div style="position:absolute;right:2px;top:2px;width:27px;height:27px;border-radius:50%;background:#fff;box-shadow:0 1px 2px rgba(0,0,0,.3)"></div></div>')]
    rs = []
    for i, (c, g, title, sub, trail) in enumerate(rows):
        div = f"border-top:1px solid #E6DAC0;" if i else ""
        rs.append(f'<div style="height:64px;display:flex;align-items:center;gap:12px;padding:0 14px;{div}">'
                  f'<div style="width:40px;height:40px;border-radius:12px;background:{c};border:2px solid {INK};box-sizing:border-box;display:flex;align-items:center;justify-content:center">{icon(g,20,INK)}</div>'
                  f'<div style="flex:1"><div style="font:700 16px IBMPlex;color:{INK}">{title}</div>'
                  + (f'<div style="font:400 13px IBMPlex;color:{t["text2"]}">{sub}</div>' if sub else "") +
                  f'</div><div style="display:flex;align-items:center;gap:6px">{trail}</div></div>')
    h.append(card(16, 458, 370, 260, t, 24, "".join(rs), "overflow:hidden"))
    h.append(tab_bar(t, "lock"))
    return phone("".join(h), t)


def main():
    need = ["lantern-a-unlit.png", "lantern-a-lit.png", "lantern-c-unlit.png", "lantern-c-lit.png", "sadu-straps.png", "sky-night.png", "sky-day.png"]
    missing = [n for n in need if not os.path.exists(os.path.join(ART, n))]
    if missing: sys.exit(f"missing art: {missing}")
    for n in need:
        im = Image.open(os.path.join(ART, n))
        if n.startswith("lantern"): im = im.resize((384, 576), Image.LANCZOS)
        elif n.startswith("sky"): im = im.resize((804, 1206), Image.LANCZOS)
        im.save(os.path.join(WORK, n))
    for a in ["baba", "mama", "son", "daughter", "jadd", "jaddah"]:
        shutil.copy(os.path.join(AV, f"avatar-{a}.png"), WORK)
    for f in os.listdir(FONTS): shutil.copy(os.path.join(FONTS, f), WORK)
    M = {"a": sprite_meta("lantern-a-unlit.png"), "c": sprite_meta("lantern-c-unlit.png")}
    ART_FULL = ART
    json.dump(M, open(os.path.join(WORK, "meta.json"), "w"), indent=1)
    which = int(os.environ.get("STRAP", "0"))
    st = straps()
    src = st[min(which, len(st) - 1)]
    s_home = bend(src, 402, 34, 11, "strap-home.png")
    s_fam = bend(src, 370, 3, 8, "strap-family.png")
    s_lock = bend(src, 370, 18, 9, "strap-lock.png")
    screens = [("Home · night (Isha)", home("night", M, s_home)), ("Home · midday (Dhuhr)", home("day", M, s_home)),
               ("Family khatmah", family(M, s_fam)), ("Lock", lock(M, s_lock))]
    head = """<!doctype html><html dir="rtl"><head><meta charset="utf-8">
<style>
@font-face{font-family:'Material Symbols Rounded';src:url(MaterialSymbolsRounded.ttf)}
@font-face{font-family:Alexandria;font-weight:600;src:url(Alexandria-SemiBold.ttf)}
@font-face{font-family:Alexandria;font-weight:700 900;src:url(Alexandria-ExtraBold.ttf)}
@font-face{font-family:IBMPlex;font-weight:400;src:url(IBMPlexSansArabic-Regular.ttf)}
@font-face{font-family:IBMPlex;font-weight:500 600;src:url(IBMPlexSansArabic-Medium.ttf)}
@font-face{font-family:IBMPlex;font-weight:700 900;src:url(IBMPlexSansArabic-Bold.ttf)}
body{margin:0;background:#E9E4DA;font-family:IBMPlex;zoom:2}
.phone{position:relative;width:402px;height:874px;overflow:hidden;direction:rtl}
.ms{font-family:'Material Symbols Rounded';font-variation-settings:'FILL' 1,'wght' 600;line-height:1;display:inline-block}
</style></head><body>"""
    shots = []
    for i, (cap, p) in enumerate(screens):
        open(os.path.join(WORK, f"screen{i}.html"), "w").write(head + p + "</body></html>")
        cmd = ["timeout", "90", "docker", "run", "--rm", "--name", "lanternmock", "-v", f"{WORK}:/work", "zenika/alpine-chrome",
               "--no-sandbox", "--hide-scrollbars", "--disable-gpu", "--window-size=804,1748",
               f"--screenshot=/work/screen{i}.png", f"file:///work/screen{i}.html"]
        subprocess.run(["docker", "rm", "-f", "lanternmock"], capture_output=True)
        subprocess.run(cmd, check=True, capture_output=True)
        shots.append((cap, os.path.join(WORK, f"screen{i}.png")))
    # board: phones right-to-left in tab order, rounded like a device, with a caption above each
    from PIL import ImageDraw, ImageFont
    gap, pad, cap_h = 60, 50, 70
    bw = len(shots) * 804 + (len(shots) - 1) * gap + 2 * pad
    board = Image.new("RGB", (bw, 1748 + cap_h + 2 * pad), (233, 228, 218))
    d = ImageDraw.Draw(board)
    try: f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34)
    except Exception: f = ImageFont.load_default()
    for i, (cap, path) in enumerate(shots):
        x = pad + i * (804 + gap)
        im = Image.open(path).convert("RGB").crop((0, 0, 804, 1748))
        mask = Image.new("L", im.size, 0); ImageDraw.Draw(mask).rounded_rectangle((0, 0, 803, 1747), 104, fill=255)
        frame = Image.new("RGB", (804 + 24, 1748 + 24), (27, 27, 29))
        fm = Image.new("L", frame.size, 0); ImageDraw.Draw(fm).rounded_rectangle((0, 0, frame.width - 1, frame.height - 1), 116, fill=255)
        board.paste(frame, (x - 12, pad + cap_h - 12), fm)
        board.paste(im, (x, pad + cap_h), mask)
        tw = d.textlength(cap, font=f)
        d.text((x + 402 - tw / 2, pad + 6), cap, fill=(58, 51, 42), font=f)
        Image.open(path).convert("RGB").crop((0, 0, 804, 1748)).save(os.path.join(OUT, f"screen{i}.png"))
    board.save(os.path.join(OUT, "board.png"))
    print("wrote", os.path.join(OUT, "board.png"), board.size)


if __name__ == "__main__":
    main()
