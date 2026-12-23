#!/bin/bash
# How smooth the app is (App/Debug/Smoothness.swift), on simulator $UDID with an optimised build: the numbers
# (smooth/numbers.txt), then a profile of the main thread for each thing in $PROFILES done over and over
# (smooth/<name>.txt). The app says when it is done, so nothing waits longer than it has to.
set -eo pipefail
mkdir -p smooth
stage() { echo "$(date +%T) $*" | tee -a smooth/times.txt; }
stage build
# One architecture, the whole module at once, and the pieces earlier runs compiled (cas/).
xcodebuild -project KhatmatAlBait.xcodeproj -scheme KhatmatAlBait -configuration Release \
  -destination "generic/platform=iOS Simulator" -derivedDataPath build-smooth ARCHS="$(uname -m)" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO DEBUG_INFORMATION_FORMAT=dwarf STRIP_SWIFT_SYMBOLS=NO \
  COMPILATION_CACHE_ENABLE_CACHING=YES COMPILATION_CACHE_CAS_PATH="$PWD/cas" -showBuildTimingSummary \
  build > smooth/build.log 2>&1 || { grep -E "error:" smooth/build.log | sort -u | head -20; exit 1; }
# Nothing may compile beside the measurement: it waits for $AFTER, a process of its caller's.
[ -z "${AFTER:-}" ] || while kill -0 "$AFTER" 2> /dev/null; do sleep 1; done
stage boot
xcrun simctl boot "$UDID" 2> /dev/null || true
xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" build-smooth/Build/Products/Release-iphonesimulator/KhatmatAlBait.app
# Runs the app until it says it is done, or $3 seconds; its words go to $2.
drive() {
  xcrun simctl launch --console-pty --terminate-running-process "$UDID" app.khatmatalbait.ios -screenshot "$1+ship" > "$2" 2>&1 &
  for _ in $(seq "$3"); do grep -q "SMOOTH done" "$2" 2>/dev/null && break; sleep 1; done
  xcrun simctl terminate "$UDID" app.khatmatalbait.ios > /dev/null 2>&1 || true
}
stage warm; drive smooth-warm smooth/warm.txt 40            # the first launch on a build machine is slow
stage numbers; drive "${TOUR:-smooth}" smooth/numbers.txt 240
grep SMOOTH smooth/numbers.txt || { echo "::error::the app said nothing"; exit 1; }
for what in ${PROFILES-verses pages sky scroll tabs}; do
  stage "profile $what"
  xcrun simctl launch --console-pty --terminate-running-process "$UDID" app.khatmatalbait.ios -screenshot "smooth-$what+ship" > "smooth/$what-numbers.txt" 2>&1 &
  for _ in $(seq 30); do grep -q "SMOOTH | [A-Zt]" "smooth/$what-numbers.txt" 2>/dev/null && break; sleep 1; done
  PID=$(pgrep -f 'KhatmatAlBait.app/KhatmatAlBait' | head -1)
  # The app goes on until it is closed, and is closed only once this has read it: sampled to its end, or closed
  # first, the profile came out empty.
  sudo sample "$PID" 10 1 -file "smooth/$what.txt" > /dev/null 2>&1 || echo "::warning::no profile of $what"
  xcrun simctl terminate "$UDID" app.khatmatalbait.ios > /dev/null 2>&1 || true
  wait
  sudo chmod a+r "smooth/$what.txt"; grep -q "Thread_" "smooth/$what.txt" || echo "::warning::the profile of $what is empty"
done
stage end
