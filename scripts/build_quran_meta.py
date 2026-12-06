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

meta = {
    "source": "Tanzil Project quran-data (CC BY 3.0) - https://tanzil.net",
    "suras": [
        {"name": e.get("name"), "ayas": int(e.get("ayas")), "start": int(e.get("start")),
         "type": e.get("type"), "tname": e.get("tname")}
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
