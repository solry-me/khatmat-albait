#!/bin/bash
# How smooth the app is (App/Debug/Smoothness.swift), on simulator $UDID with an optimised build: the numbers
# (smooth/numbers.txt), then a profile of the main thread while only the theme changes (smooth/theme.txt).
set -eo pipefail
mkdir -p smooth
xcodebuild -project KhatmatAlBait.xcodeproj -scheme KhatmatAlBait -configuration Release \
  -destination "generic/platform=iOS Simulator" -derivedDataPath build-smooth ARCHS="$(uname -m)" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO DEBUG_INFORMATION_FORMAT=dwarf STRIP_SWIFT_SYMBOLS=NO \
  build > smooth/build.log 2>&1 || { grep -E "error:" smooth/build.log | sort -u | head -20; exit 1; }
xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" build-smooth/Build/Products/Release-iphonesimulator/KhatmatAlBait.app
# Runs the app until it says it is done, or $3 seconds; its words go to $2.
drive() {
  xcrun simctl launch --console-pty --terminate-running-process "$UDID" app.khatmatalbait.ios -screenshot "$1" > "$2" 2>&1 &
  for _ in $(seq "$3"); do grep -q "SMOOTH done" "$2" 2>/dev/null && break; sleep 1; done
  xcrun simctl terminate "$UDID" app.khatmatalbait.ios || true
}
drive smooth+ship smooth/warm.txt 20            # the first launch on a build machine is slow
drive smooth+ship smooth/numbers.txt 300
grep SMOOTH smooth/numbers.txt || { echo "::error::the app said nothing"; exit 1; }
drive smooth-theme+ship smooth/theme-numbers.txt 120 &
sleep 6
PID=$(pgrep -f 'KhatmatAlBait.app/KhatmatAlBait' | head -1)
# Without sudo the machine lets it see the process but none of its stacks.
sudo sample "$PID" 40 1 -mayDie -file smooth/theme.txt > /dev/null 2>&1 || echo "::warning::no profile"
sudo chmod a+r smooth/theme.txt; grep -c "Thread_" smooth/theme.txt || echo "::warning::the profile is empty"
wait
grep -c SMOOTH smooth/theme-numbers.txt
