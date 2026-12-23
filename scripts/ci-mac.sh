#!/bin/bash
# Everything on one fast Mac: compiles the app once, then presses, swipes and shoots on several simulators side by
# side. What to do comes from ask.env, which scripts/ask-mac.sh writes: SCREENS (groups as in ios.yml), TESTS (a
# regular expression, or `none`), PHONE=1 for a copy to put on a phone, SMOOTH=1 to measure smoothness (on its own,
# last, or it would measure the others) PROFILES="pages tabs" to record where
# the time goes, TOUR for another tour than the usual one. Leaves everything in out/.
set -o pipefail
ROOT=$PWD; mkdir -p out
[ -f ask.env ] && . ./ask.env
stage() { echo "== $(date +%T) $*" | tee -a out/times.txt; }
# A word a minute: a job that says nothing for long is stopped. How many tests have finished, and how many screens.
( while sleep 60; do echo "$(date +%T) tests $(cat rooms/finger*/gestures/test.log 2>/dev/null | grep -cE 'Test Case .*(passed|failed)'), screens $(ls rooms/camera/shots/*.png 2>/dev/null | wc -l)"; done ) &
trap "kill $!" EXIT
xcodebuild -version | tee out/xcode.txt; sysctl -n machdep.cpu.brand_string hw.ncpu | tee -a out/xcode.txt

stage simulators
RUNTIME=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; print(sorted((r for r in json.load(sys.stdin)["runtimes"] if r["isAvailable"] and "iOS" in r["name"]), key=lambda r: [int(x) for x in r["version"].split(".")])[-1]["identifier"])')
kind() { # the newest numbered iPhone Pro, or the smallest phone there is
  xcrun simctl list devicetypes -j | WANT=$1 python3 -c '
import json,os,re,sys
names=[d["name"] for d in json.load(sys.stdin)["devicetypes"] if d["name"].startswith("iPhone")]
pro=sorted((n for n in names if re.fullmatch(r"iPhone \d+ Pro",n)), key=lambda n:int(n.split()[1]))
small=[n for n in names if "SE (3rd" in n] or [n for n in names if "mini" in n]
print((small if os.environ["WANT"]=="small" else pro)[-1])'
}
phone() { xcrun simctl create "$1" "$(kind "$2")" "$RUNTIME"; }
CODE=0
if [ "${TESTS:-}" = none ] && [ -z "${SCREENS:-}" ]; then
  # Only the phone's copy or a measurement: one simulator, and no build with the robot finger in it.
  CAMERA=$(phone camera pro)
else
# A new simulator's first start takes over two minutes: they start while the app compiles.
FINGERS=3
( for name in $(seq -f 'finger%g' $FINGERS) camera; do phone "$name" pro > "out/$name.udid"; xcrun simctl boot "$(cat "out/$name.udid")"; done
  for name in $(seq -f 'finger%g' $FINGERS) camera; do xcrun simctl bootstatus "$(cat "out/$name.udid")" -b > /dev/null; done ) & BOOTING=$!
echo "$RUNTIME: $(kind pro), $(kind small)" | tee -a out/xcode.txt

stage build
xcodebuild -project KhatmatAlBait.xcodeproj -scheme Gestures -configuration Debug -destination "generic/platform=iOS Simulator" \
  -derivedDataPath build ARCHS="$(uname -m)" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO \
  SWIFT_COMPILATION_MODE=wholemodule SWIFT_OPTIMIZATION_LEVEL=-Onone ENABLE_DEBUG_DYLIB=NO DEBUG_INFORMATION_FORMAT=dwarf \
  build-for-testing > out/build.log 2>&1 || { grep -E "error:" out/build.log | sort -u | head -20; exit 1; }
tar -czf app.tgz -C build/Build/Products Debug-iphonesimulator/KhatmatAlBait.app Debug-iphonesimulator/GestureTests-Runner.app $(cd build/Build/Products && ls *.xctestrun)

stage "waiting for the simulators"; wait $BOOTING
for n in $(seq $FINGERS); do F[$n]=$(cat "out/finger$n.udid"); done
CAMERA=$(cat out/camera.udid)
stage "press, swipe, shoot"
JOBS=()
# Each has a folder of its own to work in: the scripts write beside themselves.
room() { mkdir -p "rooms/$1"; ln -sfn "$ROOT/scripts" "rooms/$1/scripts"; ln -sfn "$ROOT/Tests" "rooms/$1/Tests"; ln -sfn "$ROOT/app.tgz" "rooms/$1/app.tgz"; }
if [ "${TESTS:-}" != none ]; then
  for n in $(seq $FINGERS); do
    room "finger$n"
    ( cd "rooms/finger$n" && UDID=${F[$n]} PART=$((n - 1)) PARTS=$FINGERS MATCH=${TESTS:-.} TESTS= bash scripts/ci-finger.sh > out.txt 2>&1 ) & JOBS+=($!)
  done
fi
if [ -n "${SCREENS:-}" ]; then
  room camera; mkdir -p rooms/camera/build/Build; ln -sfn "$ROOT/build/Build/Products" rooms/camera/build/Build/Products; touch rooms/camera/build.log
  (
    cd rooms/camera
    while read -r -d ';' group; do
      prefix=""; size=large; id=$CAMERA
      case "$group" in *:*) prefix=$(echo "${group%%:*}" | tr -d ' '); group=${group#*:} ;; esac
      case "$prefix" in
        "") ;;
        small) [ -n "$SMALL" ] || { SMALL=$(phone small small); xcrun simctl boot "$SMALL"; }; id=$SMALL ;;
        large) size=accessibility-large ;;
        *) size=$prefix ;;
      esac
      xcrun simctl ui "$id" content_size "$size"
      UDID=$id SCREENS=$group PREFIX=${prefix:+$prefix-} bash scripts/ci-shoot.sh < /dev/null
    done <<< "$SCREENS;"
  ) > out/shoot.log 2>&1 & JOBS+=($!)
fi
for j in "${JOBS[@]}"; do wait "$j" || CODE=1; done
for n in $(seq $FINGERS); do
  [ -d "rooms/finger$n/gestures" ] || continue
  mkdir -p "out/finger$n"; cp "rooms/finger$n/out.txt" "rooms/finger$n/gestures"/*.log "out/finger$n/"
  tar -czf "out/finger$n/frames.tgz" -C "rooms/finger$n/gestures" frames
done
[ -d rooms/camera/shots ] && tar -czf out/shots.tgz -C rooms/camera shots
cat out/finger*/test.log 2>/dev/null | grep -E "Test Case .*(passed|failed)|error: -" | sort -u | tee out/tests.txt | tail -90
xcrun simctl shutdown all
fi

# The phone's copy compiles beside the smoothness build, and is done before anything is measured.
if [ "${PHONE:-}" = 1 ]; then
  stage phone
  ( bash scripts/ci-phone.sh && cp phone/KhatmatAlBait.app.tgz phone/*.dSYM.tgz out/ ) & COPYING=$!
fi
if [ "${SMOOTH:-}" = 1 ]; then
  stage smooth
  UDID=$CAMERA AFTER=${COPYING:-} PROFILES=${PROFILES:-} TOUR=${TOUR:-smooth} bash scripts/ci-smooth.sh || CODE=1
  mv smooth out/smooth
fi
[ -z "${COPYING:-}" ] || wait "$COPYING" || CODE=1
stage end; cat out/times.txt
exit $CODE
