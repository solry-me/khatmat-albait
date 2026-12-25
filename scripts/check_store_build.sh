#!/bin/bash
# Fails if a built app holds anything of the Screen Time lock (LOCK.md) or of the test tools: an App Store build without Apple's permission may
# not carry it, even asleep (App Review 2.5.19). Looks through every program in the app, its extensions' too: the
# frameworks it links, the lock's names, and the lock's words (a Release build keeps only the words something says);
# then the extensions' kinds and the icons of the simulated lock. A word of seven letters or fewer it can't see: Swift
# keeps up to 15 bytes in the instructions, not as text («القفل», the tab's name, was in the build). A Debug build and
# the copy for the owner's phone fail, as they should: they play the lock. On a Mac, or on Linux with the app unpacked:
#   scripts/check_store_build.sh path/to/KhatmatAlBait.app
set -uo pipefail
export LC_ALL=C
APP=${1:-}
[ -d "$APP" ] || { echo "usage: $0 path/to/KhatmatAlBait.app" >&2; exit 2; }

FRAMEWORKS='(FamilyControls|ManagedSettings|ManagedSettingsUI|DeviceActivity|ScreenTime)\.framework/'
NAMES='FamilyControls|FamilyActivity|family-controls|ManagedSettings|DeviceActivity|com\.apple\.deviceactivity'
NAMES="$NAMES|LockController|LockShield|LockView|LockStep|LockText|LockedApp|LockedPrayer|SharedProgress|lockSelection|wirdDay"
# What only the simulator and the owner's copy have: the list that opens any screen (App/Debug/TestDesk.swift), and the
# family server's test (LiveTest.swift). A hidden feature too, by the same rule.
NAMES="$NAMES|TestDesk|LiveTest|Try every screen"
# «شاشة القفل» is the phone's own lock screen, where the widgets go.
WORDS='قفل|تطبيقات'; NOT_OURS='شاشة القفل'

linked() {
  if command -v otool > /dev/null; then otool -L "$1"
  elif command -v llvm-objdump > /dev/null; then llvm-objdump --macho --dylibs-used "$1"
  else strings -a "$1" | grep '\.framework/'      # neither here: the same paths stand in the program as text
  fi
}
FOUND=0
found() {   # found WHERE WHAT, and what was found on its input
  local lines; lines=$(sort -u | head -8)
  [ -n "$lines" ] || return 0
  FOUND=1; echo "$1: $2"; echo "$lines" | sed 's/^[[:space:]]*/    /'
}

PROGRAMS=0
while IFS= read -r -d '' f; do
  name=${f#"$APP"/}
  case "$(od -An -tx1 -N4 "$f" | tr -d ' \n')" in
    cffaedfe | cafebabe | cafebabf)
      PROGRAMS=$((PROGRAMS + 1)); echo "looking through $name"
      found "$name" "links" < <(linked "$f" | grep -E "$FRAMEWORKS")
      # Not the paths of the files it was made from, which an unstripped program lists.
      found "$name" "names" < <(strings -a "$f" | grep -vE '\.(o|swift|swiftmodule)$' | grep -oE "$NAMES")
      found "$name" "words" < <(tr '\0' '\n' < "$f" | grep -aE "$WORDS" | grep -avE "$NOT_OURS") ;;
    *)
      case "$name" in
        *Info.plist) found "$name" "names" < <(strings -a "$f" | grep -oE "$NAMES") ;;
        *Assets.car) found "$name" "pictures" < <(strings -a "$f" | grep -oE '(demo-app|scene-apps)-[a-z]+') ;;
      esac ;;
  esac
done < <(find "$APP" -type f -print0)

# An unsigned build doesn't show what the app will ask Apple for: that stands in the file it is signed with.
found "App/KhatmatAlBait.entitlements" "asks for" < <(grep -o 'family-controls' "$(dirname "$0")/../App/KhatmatAlBait.entitlements" 2> /dev/null)

found "the app" "made-up prices" < <(find "$APP" -name '*.storekit')

[ "$PROGRAMS" -gt 0 ] || { echo "no program in $APP" >&2; exit 2; }
[ "$FOUND" = 0 ] || { echo "FAILED: this build holds the lock, or what is only for testing"; exit 1; }
echo "nothing of the lock in it, nor of what is only for testing"
