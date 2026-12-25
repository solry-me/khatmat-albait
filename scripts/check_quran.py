#!/usr/bin/env python3
"""Checks the Quran text and the lists beside it by program. It only compares and reports; it never writes.

    python3 -I scripts/check_quran.py                       our files alone, no network
    python3 -I scripts/check_quran.py --online              also against Tanzil's download as it is now
    python3 -I scripts/check_quran.py --complex FILE.json   also against the King Fahd Complex's Hafs text

FILE.json is hafsData_v2-0.json from the Complex's UthmanicHafs_v2-0.zip (MD5 as the Complex published it:
CF6841AEA5B1D1FD70D032B43FF08278). It isn't kept in this repository. The Complex's site no longer had it on
25 Dec 2026; the Internet Archive does, under download.qurancomplex.gov.sa/resources_dev/.

How the verses are shown and copied is tested over the whole text in QuranAsShownTests.swift. The lines of the app
that test repeats are held here (APP_LINES).
"""
import argparse
import collections
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import unicodedata
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "Packages", "WirdCore", "Sources", "WirdCore", "Resources")
TEXT, META = os.path.join(DATA, "quran-uthmani.txt"), os.path.join(DATA, "quran-meta.json")

# Tanzil, Uthmani, version 1.1: with pause marks, sajda and rub-el-hizb signs; with tatweel under the small
# alefs, so that in our font they stand beside the other marks and not on them, and without sequential tanwin. Read on
# 25 December 2026; but for its 6,036 more tatweels it is byte for byte the file without them, used until then.
TANZIL_SHA256 = "7f30c647331a61100ebf24a80507dc0fcdd9f2df97f1312b5b2dfcb982a7f326"
TANZIL_URL = ("https://tanzil.net/pub/download/index.php?marks=true&sajdah=true&rub=true&tatweel=true"
              "&quranType=uthmani&outType=txt-2&agree=true")
# The first verse of each page, equal on 25 Dec 2026 to the page fonts of the Madinah mushaf's 1405 print (all 604).
# The 1421 print begins 25 of its pages at another verse.
PAGES_SHA256 = "ed5283d232fee00a6f89d23007f98bafc78ffcd67987e879fb5b6a7bbeb9dda5"

# (sura, aya): the list's quarter 106 opens at 15:50, the ۞ of every text at 15:49. A fault of Tanzil's list.
QUARTER_WITHOUT_ITS_SIGN, SIGN_WITHOUT_ITS_QUARTER = {(15, 50)}, {(15, 49)}

APP_LINES = {
    "App/Reader/QuranPageContent.swift": [
        "let body = Quran.heldTogether(quran.displayParts(ref).body)",
        'text.append(NSAttributedString(string: body + "\\u{00A0}", attributes: textAttrs))',
        'text.append(NSAttributedString(string: "\\u{06DD}" + ref.aya.ar, attributes: markerAttrs))',
        'if i < refs.count - 1 { text.append(NSAttributedString(string: " ", attributes: textAttrs)) }',
    ],
    "App/Reader/VerseReader.swift": [
        "let quote = Copy.Reader.quote(text, sura: sura, aya: ref.aya)",
        "UIPasteboard.general.string = quote",
        "ShareLink(item: quote)",
    ],
    "App/Copy/Copy.swift": [
        'static func quote(_ text: String, sura: String, aya: Int) -> String { "﴿\\(text)﴾ [\\(sura): \\(aya.ar)]" }',
        'static func spokenVerse(_ n: Int, _ body: String) -> String { "الآية \\(n.ar)، \\(body)" }',
    ],
}

PAUSES = "\u06D6\u06D7\u06D8\u06D9\u06DA\u06DB"
QUARTER, SAJDA, SAKTAH = "\u06DE", "\u06E9", "\u06DC"

problems = []


def check(good, words):
    print(("ok    " if good else "WRONG ") + words)
    if not good:
        problems.append(words)


def read(*path):
    with open(os.path.join(ROOT, *path), encoding="utf-8") as f:
        return f.read()


def verses(raw):
    out = {}
    for line in raw.decode("utf-8").split("\n"):
        if line and not line.startswith("#"):
            sura, aya, words = line.split("|", 2)
            out[int(sura), int(aya)] = words
    return out


def glyphs(path):
    """The code points a font has a glyph for (cmap formats 4 and 12)."""
    with open(path, "rb") as f:
        d = f.read()
    tables = {d[12 + 16 * i:16 + 16 * i]: struct.unpack(">I", d[20 + 16 * i:24 + 16 * i])[0]
              for i in range(struct.unpack(">H", d[4:6])[0])}
    at, found = tables[b"cmap"], set()
    for i in range(struct.unpack(">H", d[at + 2:at + 4])[0]):
        t = at + struct.unpack(">I", d[at + 8 + 8 * i:at + 12 + 8 * i])[0]
        kind = struct.unpack(">H", d[t:t + 2])[0]
        if kind == 12:
            for g in range(struct.unpack(">I", d[t + 12:t + 16])[0]):
                first, last, glyph = struct.unpack(">3I", d[t + 16 + 12 * g:t + 28 + 12 * g])
                found.update(c for c in range(first, last + 1) if glyph + c - first)
        elif kind == 4:
            n = struct.unpack(">H", d[t + 6:t + 8])[0] // 2
            def row(k, start, sign="H"):
                return struct.unpack(f">{n}{sign}", d[start + 2 * n * k:start + 2 * n * (k + 1)])
            ends, starts = row(0, t + 14), row(1, t + 16)
            deltas, offsets = row(2, t + 16, "h"), row(3, t + 16)
            for s in range(n):
                for c in range(starts[s], min(ends[s], 0xFFFE) + 1):
                    glyph = c
                    if offsets[s]:
                        p = t + 16 + 6 * n + 2 * s + offsets[s] + 2 * (c - starts[s])
                        glyph = struct.unpack(">H", d[p:p + 2])[0]
                        if not glyph:
                            continue
                    if (glyph + deltas[s]) & 0xFFFF:
                        found.add(c)
    return found


def ours():
    with open(TEXT, "rb") as f:
        raw = f.read()
    text = verses(raw)
    with open(META, encoding="utf-8") as f:
        meta = json.load(f)
    check(hashlib.sha256(raw).hexdigest() == TANZIL_SHA256, "the text file is Tanzil's, byte for byte, its notice included")
    check(list(text) == [(s, a) for s, info in enumerate(meta["suras"], 1) for a in range(1, info["ayas"] + 1)]
          and len(text) == 6236, "6,236 verses in 114 suras, in order, as many in each as the list says")

    # The list is Tanzil's, remade from the file it came from.
    with tempfile.TemporaryDirectory() as folder:
        made = os.path.join(folder, "meta.json")
        subprocess.run([sys.executable, "-I", os.path.join(ROOT, "scripts", "build_quran_meta.py"),
                        os.path.join(ROOT, "scripts", "quran-data.xml"), made], check=True, stdout=subprocess.DEVNULL)
        with open(made, encoding="utf-8") as f:
            check(json.load(f) == meta, "quran-meta.json is what build_quran_meta.py makes of Tanzil's quran-data.xml")
    check(hashlib.sha256(json.dumps(meta["pages"]).encode()).hexdigest() == PAGES_SHA256 and len(meta["pages"]) == 604,
          "the 604 pages begin as in the Madinah mushaf of 1405")
    check([k for k, t in text.items() if SAJDA in t] == [tuple(x) for x in meta["sajdas"]], "the 15 sajdas are where the text has ۩")
    signs, quarters = {k for k, t in text.items() if QUARTER in t}, {tuple(x) for x in meta["quarters"]}
    check(signs - quarters == SIGN_WITHOUT_ITS_QUARTER and {q for q in quarters - signs if q[1] != 1} == QUARTER_WITHOUT_ITS_SIGN,
          "the quarters open where the text has ۞, but for number 106 (the list says 15:50, the text 15:49)")
    check({tuple(x) for x in meta["juzs"]} <= quarters, "every juz opens a quarter")

    shown = set("".join(text.values())) | set("\u00A0\u06DD٠١٢٣٤٥٦٧٨٩")
    missing = {ord(c) for c in shown} - glyphs(os.path.join(ROOT, "App", "Resources", "Fonts", "AmiriQuran.ttf"))
    check(not missing, f"the font has a glyph for each of the {len(shown)} characters shown" + "".join(f" U+{c:04X}" for c in sorted(missing)))
    for path, lines in APP_LINES.items():
        source = read(*path.split("/"))
        for line in lines:
            check(line in source, f"{path} still has: {line[:70]}")
    return text


def online():
    # A plain client name: nothing about the app goes out.
    with urllib.request.urlopen(urllib.request.Request(TANZIL_URL, headers={"User-Agent": "curl"}), timeout=45) as r:
        theirs = r.read()
    with open(TEXT, "rb") as f:
        mine = f.read()
    check(theirs == mine, "the text is Tanzil's download as it is now")
    if theirs != mine:
        a, b = verses(mine), verses(theirs)
        for k in sorted(set(a) | set(b)):
            if a.get(k) != b.get(k):
                print(f"  {k[0]}:{k[1]}\n    ours   {a.get(k)}\n    theirs {b.get(k)}")


def words_and_pauses(text, theirs):
    """The verse's words in one spelling, and its pause marks with the number of words before each."""
    text = text.replace("\u00A0", " ")
    if theirs:
        text = "".join(c for c in text if ord(c) < 0xFB50)                         # the verse's number is a glyph
        text = text.replace("\u06E4", "")                                        # the line over a sajda's word
        text = text.replace("\u0652", "\u06DF").replace("\u06E1", "\u0652")        # silent letter; sukun
        text = text.translate({0x0657: 0x064B, 0x065E: 0x064C, 0x0656: 0x064D})    # open tanwin
        text = text.replace("\u064A\u0655", "\u0626").replace("\u0648\u0655", "\u0624")   # hamza under its letter
        text = text.replace("\u0623\u0653", "\u064E\u0654\u0627")                # hamza and madda on lam-alef
    else:
        # Tanwin before a small meem: the Complex writes the one vowel, and the meem for the other.
        for tanwin, vowel, meem in ("\u064B\u064E\u06E2", "\u064C\u064F\u06E2", "\u064D\u0650\u06ED"):
            text = text.replace(tanwin + meem, vowel + meem)
    text = text.replace("\u064A", "\u0649").replace("\u0640", "")                # yaʾ's dots; tatweel
    words, pauses = [], []
    for token in text.split():
        kept = ""
        for i, c in enumerate(token):
            alone = c == SAKTAH and (i == len(token) - 1 or token[i + 1] in PAUSES)
            if c in PAUSES or alone:
                pauses.append((len(words) + bool(kept), c))
            elif c not in (QUARTER, SAJDA):
                kept += c
        if kept:
            marks = re.findall(r"[^\u064B-\u065F\u0670\u06D6-\u06ED][\u064B-\u065F\u0670\u06D6-\u06ED]*|^[\u064B-\u065F\u0670\u06D6-\u06ED]+",
                               unicodedata.normalize("NFD", kept))
            words.append("".join(m[0] + "".join(sorted(m[1:])) for m in marks))
    return words, pauses


def complex_text(text, path):
    with open(path, encoding="utf-8-sig") as f:
        theirs = {(v["sura_no"], v["aya_no"]): v["aya_text"] for v in json.load(f)}
    check(set(theirs) == set(text), "the Complex numbers the same verses")
    left, pauses = [], collections.Counter()
    for (sura, aya), words in text.items():
        if aya == 1 and sura not in (1, 9):
            words = words.split(" ", 4)[4]
        (a, p), (b, q) = words_and_pauses(words, False), words_and_pauses(theirs[sura, aya], True)
        if a != b:
            left.append((sura, aya))
            print(f"  {sura}:{aya}\n    ours   {words}\n    theirs {theirs[sura, aya]}")
        pauses["ours"] += len(p)
        pauses["the Complex's"] += len(q)
        pauses["verses whose pause marks differ"] += p != q
    # 15:7, 27:20, 36:22: two words written apart or together. 2:72: where the hamza is encoded. 12:11: which dot
    # stands for ishmam. 17:7: a small waw their font adds by itself. 52:37: their font lowers the small seen.
    check(left == [(2, 72), (12, 11), (15, 7), (17, 7), (27, 20), (36, 22), (52, 37)],
          f"letters and vowels are the Complex's in all but {len(left)} verses, the seven known")
    print("      pause marks (theirs follow the 1421 print, ours the 1405):", dict(pauses))


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("--online", action="store_true")
    args.add_argument("--complex", metavar="FILE.json")
    args = args.parse_args()
    text = ours()
    if args.online:
        online()
    if args.complex:
        complex_text(text, args.complex)
    print(f"{len(problems)} wrong" if problems else "all as it should be")
    sys.exit(bool(problems))


if __name__ == "__main__":
    main()
