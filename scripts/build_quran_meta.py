#!/usr/bin/env python3
"""Turn Tanzil's quran-data.xml into the compact JSON WirdCore loads.

Source: Tanzil Project quran-data.xml (CC BY 3.0, https://tanzil.net).
Usage: python3 -I scripts/build_quran_meta.py scripts/quran-data.xml Packages/WirdCore/Sources/WirdCore/Resources/quran-meta.json
"""
import json, sys, xml.etree.ElementTree as ET

src, dst = sys.argv[1], sys.argv[2]
root = ET.parse(src).getroot()

def refs(tag):
    return [[int(e.get("sura")), int(e.get("aya"))] for e in root.iter(tag)]

# A few sura names in Tanzil's metadata are spelled loosely, and the reader shows them in its header
# and index («سورة ابراهيم» with no hamza). These are the names as modern Arabic and the printed
# mushaf's index write them. Only the display names change: the Quran text is a separate file and
# is never touched, and the page, juz and verse data are Tanzil's as they are.
NAME_FIXES = {
    14: "إبراهيم",    # ابراهيم: the hamza under the alef was missing
    34: "سبأ",        # سبإ: the verse's Uthmani spelling, not the name as it's written
    76: "الإنسان",    # الانسان: the hamza was missing
    78: "النبأ",      # النبإ: as Saba'
    82: "الانفطار",   # الإنفطار: a form VII noun starts with a connecting alef, which takes no hamza
    84: "الانشقاق",   # الإنشقاق: as al-Infitar
}

meta = {
    "source": "Tanzil Project quran-data (CC BY 3.0) - https://tanzil.net"
              " - changes: the spelling of six sura names (scripts/build_quran_meta.py)",
    "suras": [
        {"name": NAME_FIXES.get(int(e.get("index")), e.get("name")), "ayas": int(e.get("ayas")),
         "start": int(e.get("start")), "type": e.get("type"), "tname": e.get("tname")}
        for e in root.iter("sura")
    ],
    "pages": refs("page"),
    "juzs": refs("juz"),
    "quarters": refs("quarter"),
    "sajdas": refs("sajda"),
}
assert len(meta["suras"]) == 114 and len(meta["pages"]) == 604 and len(meta["juzs"]) == 30 and len(meta["quarters"]) == 240
with open(dst, "w", encoding="utf-8") as f:
    json.dump(meta, f, ensure_ascii=False, separators=(",", ":"))
print("wrote", dst)
