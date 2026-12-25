#!/bin/bash
# Installs the built app on simulator $UDID and captures each screen in $SCREENS into shots/, each file's
# name starting with $PREFIX (the phone or text size, when it isn't the usual one).
APP=build/Build/Products/Debug-iphonesimulator/KhatmatAlBait.app
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$UDID" "$APP"
# The app writes tmp/screenshot-ready once its screen (and any sheet) is up
# (ScreenshotMode.markReady); each shot waits for it instead of guessing a delay.
READY="$(xcrun simctl get_app_container "$UDID" app.khatmatalbait.ios data)/tmp/screenshot-ready"
mkdir -p shots
# The first launch after install is slow; warm it up so the first shot isn't blank. It
# waits for the app's ready file (up to 40 s) rather than a fixed 25 s.
rm -f "$READY"
xcrun simctl launch "$UDID" app.khatmatalbait.ios -screenshot home > /dev/null || true
waited=0
while [ ! -f "$READY" ] && [ $waited -lt 40 ]; do sleep 1; waited=$((waited + 1)); done
echo "warm-up ready after ${waited}s"
xcrun simctl terminate "$UDID" app.khatmatalbait.ios || true
# A blank shot is the plain launch screen, a tiny PNG for the screen's size: under 200 KB on a Pro,
# 64 KB on an SE (a fixed 200 KB called its plain onboarding pages blank).
xcrun simctl io "$UDID" screenshot shots/.size.png > /dev/null
BLANK=$(sips -g pixelWidth -g pixelHeight shots/.size.png | awk '/pixel/{p=p?p*$2:$2} END{print int(p/15.8)}'); rm -f shots/.size.png
echo "a shot under $BLANK bytes is blank"
for s in $SCREENS; do
  # "home%sa": the screen on a phone set to Saudi Arabia, where the phone's own calendar is Umm al-Qura: a reminder
  # built without naming its calendar is set for the Hijri year 2026 there.
  region=(); [[ "$s" == *%sa* ]] && region=(-AppleLocale ar_SA -AppleLanguages "(ar)")
  s=${s/\%sa/}; saved=$s; [ ${#region[@]} -gt 0 ] && saved="$s-sa"
  name=${s%@*}; mode=light
  [[ "$s" == *@dark ]] && mode=dark
  xcrun simctl ui "$UDID" appearance "$mode"
  if [[ "$name" == launch-* ]]; then
    # "launch-home-t2130": that screen's first ten seconds, frame by frame from a cold start, to see
    # what someone opening the app sees before it settles.
    mkdir -p "shots/$name"
    xcrun simctl terminate "$UDID" app.khatmatalbait.ios > /dev/null 2>&1 || true
    now() { python3 -c 'import time; print(int(time.time()*1000))'; }
    # Ten seconds from the moment the screen is up, and a dozen pictures of it: a slow Mac once spent the ten seconds
    # opening the app, and the film was of the phone's home screen.
    rm -f "$READY"; up=; seen=0
    t0=$(now); xcrun simctl launch "$UDID" app.khatmatalbait.ios -screenshot "${name#launch-}" > /dev/null
    while t=$(( $(now) - t0 )); [ $t -lt 120000 ]; do
      if [ -z "$up" ] && [ -f "$READY" ]; then
        up=$t; grep -q behind "$READY" && xcrun simctl launch "$UDID" app.khatmatalbait.ios > /dev/null
      fi
      [ -n "$up" ] && [ $((t - up)) -gt 10000 ] && [ $seen -ge 12 ] && break
      xcrun simctl io "$UDID" screenshot --type=jpeg "shots/$name/$(printf %06d $t).jpg" > /dev/null 2>&1 && [ -n "$up" ] && seen=$((seen + 1))
    done
    echo "$name: up after ${up:-never} ms, $seen pictures since"
    [ -n "$up" ] && [ $seen -ge 12 ] || echo "::warning::$name: only $seen pictures of the screen itself"
    xcrun simctl terminate "$UDID" app.khatmatalbait.ios || true
    continue
  fi
  if [ "$name" = "motion" ]; then
    # The motion demo (App/Home/HomeView.swift playMotionDemo) as a burst of frames, each
    # named by its time in ms; they're stitched into a video afterwards. (simctl's
    # recordVideo keeps a single frame on the headless runner.)
    mkdir -p shots/motion
    xcrun simctl launch "$UDID" app.khatmatalbait.ios -screenshot motion > /dev/null
    t0=$(python3 -c 'import time; print(int(time.time()*1000))')
    while :; do
      t=$(( $(python3 -c 'import time; print(int(time.time()*1000))') - t0 ))
      [ $t -gt 34000 ] && break
      xcrun simctl io "$UDID" screenshot --type=jpeg "shots/motion/$(printf %06d $t).jpg" > /dev/null 2>&1 || true
    done
    ls shots/motion | wc -l
    xcrun simctl terminate "$UDID" app.khatmatalbait.ios || true
    continue
  fi
  rm -f "$READY"
  xcrun simctl launch "$UDID" app.khatmatalbait.ios -screenshot "$name" ${region[@]+"${region[@]}"} > /dev/null
  waited=0
  while [ ! -f "$READY" ] && [ $waited -lt 30 ]; do sleep 1; waited=$((waited + 1)); done
  if [ ! -f "$READY" ]; then
    # Late, or stuck? Two seconds of its main thread tell the two apart: a slow runner shows the app
    # idle or still launching, a layout that never settles shows the same SwiftUI frames busy.
    echo "::warning::$s never reported ready (waited ${waited}s)"
    mkdir -p shots/late
    PID=$(pgrep -f 'KhatmatAlBait.app/KhatmatAlBait' | head -1)
    if [ -n "$PID" ]; then sample "$PID" 2 -file "shots/late/${s/@/-}.txt" > /dev/null 2>&1 || true
    else echo "the app isn't running" > "shots/late/${s/@/-}.txt"; fi
  fi
  # Six pictures in 1,200 showed the phone's home screen: is the app gone (a crash), or only still behind it?
  alive() { pgrep -f 'KhatmatAlBait.app/KhatmatAlBait' > /dev/null && echo alive || echo GONE; }
  STATE="$(cat "$READY" 2>/dev/null || echo late) $(alive)"
  sleep 1
  out="shots/$PREFIX${saved/@/-}.png"
  xcrun simctl io "$UDID" screenshot "$out" > /dev/null
  # Still on the plain launch screen (a tiny PNG)? Give it longer, then relaunch once.
  for try in 1 2 3; do
    [ "$(stat -f%z "$out")" -gt "$BLANK" ] && break
    if [ $try -eq 3 ]; then
      echo "::warning::$s still blank; relaunching"
      xcrun simctl terminate "$UDID" app.khatmatalbait.ios || true
      xcrun simctl launch "$UDID" app.khatmatalbait.ios -screenshot "$name" ${region[@]+"${region[@]}"} > /dev/null
    fi
    sleep 4
    xcrun simctl io "$UDID" screenshot "$out" > /dev/null
  done
  [ "$(stat -f%z "$out")" -gt "$BLANK" ] || echo "::warning::$s blank after retries"
  STATE="$STATE, after the picture $(alive)"; echo "state of $s: $STATE"
  case "$STATE" in
    *GONE*) echo "::warning::$s: the app had closed by itself" ;;
    behind*)
      # Brought to the front, and the picture taken again.
      xcrun simctl launch "$UDID" app.khatmatalbait.ios > /dev/null; sleep 4; xcrun simctl io "$UDID" screenshot "$out" > /dev/null ;;
  esac
  xcrun simctl terminate "$UDID" app.khatmatalbait.ios || true
done
ls -la shots
# Crash reports from this run, if any, go up with the shots.
mkdir -p shots/crashes
find ~/Library/Logs/DiagnosticReports -name 'KhatmatAlBait*' -newer build.log -exec cp {} shots/crashes/ \; 2>/dev/null || true
ls shots/crashes
