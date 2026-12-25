#!/bin/bash
# The app's number in the App Store, put where the invitation needs it, and the invitation's link turned on (INVITES.md,
# steps 6 and 7). Apple gives the number the day the app's record is made, before any review, so version 1.0 carries it:
#   scripts/set_store_id.sh 1234567890
# Commit what it changes; the page goes online when `main` is pushed, the link with the next build.
set -euo pipefail
cd "$(dirname "$0")/.."
ID=${1:-}
[[ "$ID" =~ ^[0-9]{9,11}$ ]] || { echo "usage: $0 THE_APPS_NUMBER (digits only, as in apps.apple.com/app/id1234567890)" >&2; exit 2; }
python3 -I - "$ID" <<'PY'
import re, sys
def change(path, pattern, new):
    text = open(path, encoding="utf-8").read()
    text, n = re.subn(pattern, new, text)
    if n != 1: sys.exit(f"{path}: found {n} places instead of one")
    open(path, "w", encoding="utf-8").write(text)
change("docs/join.html", r'(class="button store" href="https://apps\.apple\.com/app/id)\d*"', rf'\g<1>{sys.argv[1]}"')
change("App/Model/AppSettings.swift", r"static let invitePage = (?:true|false)", "static let invitePage = true")
PY
python3 -I scripts/check_refs.py
git --no-pager diff --stat -- docs/join.html App/Model/AppSettings.swift
