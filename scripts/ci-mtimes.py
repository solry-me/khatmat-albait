#!/usr/bin/env python3
"""Lets CI reuse the last build (a cached DerivedData) instead of compiling everything again.

A fresh checkout gives every file a new modification time, so Xcode would treat all of them as
changed. After a build, `save` records each input file's content hash and time; after restoring
the cache, `restore` gives the files whose content is unchanged their old time back, so only the
files that really changed are rebuilt.

    python3 scripts/ci-mtimes.py save build/.input-times
    python3 scripts/ci-mtimes.py restore build/.input-times
"""
import hashlib
import json
import os
import sys

ROOTS = ["App", "Shared", "Extensions", "Packages/WirdCore", "KhatmatAlBait.xcodeproj"]
SKIP = {".build", ".swiftpm"}


def inputs():
    for root in ROOTS:
        for folder, dirs, files in os.walk(root):
            dirs[:] = [d for d in dirs if d not in SKIP]
            for name in files:
                yield os.path.join(folder, name)


def digest(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    mode, record = sys.argv[1], sys.argv[2]
    if mode == "save":
        times = {p: [digest(p), os.stat(p).st_mtime] for p in inputs()}
        with open(record, "w") as f:
            json.dump(times, f)
        print(f"recorded {len(times)} files")
        return
    if not os.path.exists(record):
        print("no record: everything builds")
        return
    with open(record) as f:
        old = json.load(f)
    kept = changed = 0
    for path in inputs():
        entry = old.get(path)
        if entry and entry[0] == digest(path):
            try:
                os.utime(path, (entry[1], entry[1]))
                kept += 1
                continue
            except PermissionError:
                pass
        changed += 1
    print(f"{kept} unchanged files keep their times; {changed} new or changed")


if __name__ == "__main__":
    main()
