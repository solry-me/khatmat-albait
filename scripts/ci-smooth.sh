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
stage boot
xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" build-smooth/Build/Products/Release-iphonesimulator/KhatmatAlBait.app
# Runs the app until it says it is done, or $3 seconds; its words go to $2.
drive() {
  xcrun simctl launch --console-pty --terminate-running-process "$UDID" app.khatmatalbait.ios -screenshot "$1+ship" > "$2" 2>&1 &
  for _ in $(seq "$3"); do grep -q "SMOOTH done" "$2" 2>/dev/null && break; sleep 1; done
  xcrun simctl terminate "$UDID" app.khatmatalbait.ios > /dev/null 2>&1 || true
}
stage warm; drive smooth-warm smooth/warm.txt 40            # the first launch on a build machine is slow
stage numbers; drive smooth smooth/numbers.txt 240
grep SMOOTH smooth/numbers.txt || { echo "::error::the app said nothing"; exit 1; }
for what in ${PROFILES:-theme home tabs}; do
  stage "profile $what"
  drive "smooth-$what" "smooth/$what-numbers.txt" 60 &
  sleep 5
  PID=$(pgrep -f 'KhatmatAlBait.app/KhatmatAlBait' | head -1)
  # Without sudo the machine lets it see the process but none of its stacks.
  sudo sample "$PID" 20 1 -mayDie -file "smooth/$what.txt" > /dev/null 2>&1 || echo "::warning::no profile of $what"
  wait
  sudo chmod a+r "smooth/$what.txt"; grep -q "Thread_" "smooth/$what.txt" || echo "::warning::the profile of $what is empty"
done
stage end
