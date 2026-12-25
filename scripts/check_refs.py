#!/usr/bin/env python3
"""Finds uses of text, colours, fonts and art names that don't exist, wording the owner dropped, and an invitation
page (docs/join.html) that no longer agrees with the app.

`swiftc -parse` on Linux doesn't type-check, so removing a line of Copy that a screen still used only
showed after a ten-minute CI build. Run it before pushing:

    python3 -I scripts/check_refs.py
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCES = [f for d in ("App", "Shared", "Extensions", "Widgets")
           for f in glob.glob(os.path.join(ROOT, d, "**", "*.swift"), recursive=True)]


VOWELS = re.compile("[\u064b-\u0652\u0670]")
DROPPED = re.compile("(?<![\u0621-\u064a])[وفبلك]{0,2}(?:ال|ل)?(?:ورد|أوراد)(?:ك|كم|ي|ه|ها|نا|هم)?(?![\u0621-\u064a])|\u00b7|\u2022")


def clean(text):
    """The code without comments or the words inside strings (their interpolations stay)."""
    text = re.sub(r"//[^\n]*", "", text)
    return text


def members(text):
    """Every `Outer.Inner.name` declared in enums and extensions, e.g. Copy.Home.title."""
    found, path, depth = set(), [], 0
    for line in clean(text).split("\n"):
        bare = re.sub(r'"(?:\\.|[^"\\])*"', '""', line)
        opened = re.match(r"\s*(?:public |private |fileprivate )?(?:enum|extension|struct) ([\w.]+)", bare)
        if opened and "{" in bare:
            path.append((opened.group(1), depth))
            if bare.count("{") > bare.count("}"):
                found.add(".".join(n for n, _ in path))
        else:
            m = re.match(r"\s*(?:@\w+ )?static (?:let|var|func) (\w+)", bare)
            if m and path:
                found.add(".".join(n for n, _ in path) + "." + m.group(1))
            for case in re.findall(r"^\s*case ([\w, ]+)$", bare):
                found.update(".".join(n for n, _ in path) + "." + c.strip() for c in case.split(","))
        depth += bare.count("{") - bare.count("}")
        while path and depth <= path[-1][1]:
            path.pop()
    return found


def invitation_page():
    """The page is its own copy of two things the app decides: its address, and what a code looks like."""
    def read(*path):
        return open(os.path.join(ROOT, *path), encoding="utf-8").read()
    page, config = read("docs", "join.html"), read("App", "Model", "AppSettings.swift")
    reader = read("Packages", "WirdCore", "Sources", "WirdCore", "InviteCode.swift")
    address = re.search(r'invitePageURL = URL\(string: "([^"]+)"', config).group(1)
    letters = re.search(r'alphabet = Set\("(\w+)"', reader).group(1)
    length = re.search(r"length = (\d+)", reader).group(1)
    shape = re.search(r"/\^(\[[^\]]+\])\{(\d+)\}", page)
    bad = []
    if f'property="og:url" content="{address}"' not in page:
        bad.append(f"docs/join.html: its og:url isn't Config.invitePageURL ({address})")
    if "static let invitePage = true" in config and not re.search(r'apps\.apple\.com/app/id\d+"', page):
        bad.append("docs/join.html: invitations carry its link, and it has no App Store number yet (scripts/set_store_id.sh)")
    if "JOIN.HTML#" not in reader or not address.endswith("/join.html"):
        bad.append("InviteCode.swift: doesn't look for the end of Config.invitePageURL")
    if not shape or shape.group(2) != length or \
            set(filter(re.compile(shape.group(1)).match, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")) != set(letters):
        bad.append("docs/join.html: accepts other codes than InviteCode.swift")
    bad += [f"docs/join.html:{n}: dropped wording" for n, line in enumerate(page.split("\n"), 1)
            if DROPPED.search(VOWELS.sub("", line))]
    return bad



def forgotten_files():
    """A Swift file the Xcode project doesn't know is never compiled, and its tests never run: gen-project.sh adds it."""
    project = open(os.path.join(ROOT, "KhatmatAlBait.xcodeproj/project.pbxproj"), encoding="utf-8").read()
    return [f"{os.path.relpath(f, ROOT)}: not in the Xcode project; run scripts/gen-project.sh"
            for folder in ("App", "Shared", "Widgets", "Extensions/Widgets", "Tests/Gestures")
            for f in glob.glob(os.path.join(ROOT, folder, "**", "*.swift"), recursive=True)
            if f"/* {os.path.basename(f)} */" not in project]


def main():
    texts = {f: open(f, encoding="utf-8").read() for f in SOURCES}
    known = set()
    for text in texts.values():
        known |= {m for m in members(text) if m.split(".")[0] in ("Copy", "Palette", "Typo", "Art", "Metrics")}
    bad = invitation_page() + forgotten_files()
    for f, text in texts.items():
        for n, line in enumerate(clean(text).split("\n"), 1):
            for ref in re.findall(r"\b(Copy(?:\.[A-Z]\w+)+\.[a-z]\w*|(?:Palette|Typo|Art|Metrics)\.[a-z]\w*)", line):
                if ref not in known:
                    bad.append(f"{os.path.relpath(f, ROOT)}:{n}: {ref}")
        # A word the app doesn't use for the day's reading, and dots between words.
        for n, line in enumerate(text.split("\n"), 1):
            for words in re.findall(r'"((?:\\.|[^"\\])*)"', re.sub(r"\s//.*", "", line)):
                if DROPPED.search(VOWELS.sub("", words)):
                    bad.append(f"{os.path.relpath(f, ROOT)}:{n}: dropped wording: {words}")
        # Text("\\(a) \\(b)") is a format string: iOS isolates each piece and lays the line out left to right,
        # so «صفحة في اليوم» came out as «في اليوم صفحة». Text(verbatim:) keeps the sentence whole.
        for n, line in enumerate(clean(text).split("\n"), 1):
            if re.search(r'Text\("[^"]*\\\([^"]*[ ،][^"]*\\\(', line):
                bad.append(f"{os.path.relpath(f, ROOT)}:{n}: use Text(verbatim:) for a sentence made of pieces")
            # Whatever else changes as such an animation begins goes to and fro with it for as long as the page is up. On a
            # phone the light under the family's painting stood 35 points to the left; no simulator ever showed it.
            if "repeatForever" in line:
                bad.append(f"{os.path.relpath(f, ROOT)}:{n}: go by the clock (TimelineView), as `Breathing` does")
    print("\n".join(bad) if bad else f"all references exist ({len(known)} names)")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
