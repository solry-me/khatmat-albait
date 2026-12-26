#!/bin/bash
# The robot finger on simulator $UDID, filmed frame by frame. Runs part $PART of $PARTS of the tests in $TESTS
# (a file of Tests/Gestures; all of them if not said), each $TIMES times; or, with $PICK,
# its share of every test anywhere whose name or class matches it.
# Leaves gestures/ with the log, the frames and what the app itself saw of each swipe.
mkdir -p products gestures/frames
tar -xzf app.tgz -C products
names() { grep -hoE 'class [A-Za-z0-9]+: XCTestCase|func test[A-Za-z0-9_]+' "$@"; }
# Every PARTSth test, read from the file itself, so a new one is always in one part or another.
ONLY=$(names Tests/Gestures/${TESTS:-*.swift} | awk -v h="$PART" -v p="$PARTS" \
  '$1 == "class" {c = $2; sub(":", "", c); next} $1 == "func" && n++ % p == h {print "-only-testing:GestureTests/" c "/" $2}')
if [ -n "$PICK" ]; then
  # By test or by class (`GestureTests`, `ButtonTests`).
  picked() { names Tests/Gestures/*.swift | awk -v p="$1" \
    '$1 == "class" {c = $2; sub(":", "", c); next} c "/" $2 ~ p {print "-only-testing:GestureTests/" c "/" $2}'; }
  ONLY=$(picked "$PICK")
  # Shared out as well, unless there are fewer than machines: each doing them all takes half an hour.
  [ "$(echo "$ONLY" | wc -l)" -ge "${PARTS:-1}" ] && ONLY=$(echo "$ONLY" | awk -v h="${PART:-0}" -v p="${PARTS:-1}" '(NR - 1) % p == h')
  # A word that names nothing must not go unnoticed beside others that do: a round without a swipe would look passed.
  case "$PICK" in *[\(\[]*) ;; *)
    IFS='|' read -ra WORDS <<< "$PICK"
    for w in "${WORDS[@]}"; do [ -n "$(picked "$w")" ] || { echo "::error::no test is called $w"; exit 1; }; done ;;
  esac
fi
[ -n "$ONLY" ] || { echo "no tests found"; exit 1; }
# Started long ago by ci-pick-sim.sh, but not always done with it on a slow machine.
xcrun simctl bootstatus "$UDID" -b
echo "$ONLY"
# xcodebuild refuses "once" as a number of repetitions.
AGAIN=""; [ "${TIMES:-1}" -gt 1 ] && AGAIN="-test-iterations $TIMES"
if [ "$SLOW" = true ]; then
  # Every movement ten times as slow (the Simulator's own Slow Animations) and filmed whole, to be stepped through: what
  # the middle of a change looks like, which a frame a second never catches. Not for telling whether a test passes: its
  # waits are for the real speed.
  NAME=com.apple.UIKit.SimulatorSlowMotionAnimationState
  xcrun simctl spawn "$UDID" notifyutil -w $NAME > /dev/null 2>&1 &      # the state lasts while someone listens for it
  # Said again and again: an app hears it only while it runs, and every test starts its own.
  ( while :; do xcrun simctl spawn "$UDID" notifyutil -s $NAME 1 -p $NAME > /dev/null 2>&1; sleep 2; done ) &
  SLOWS=$!
  date +%s > gestures/film-start
  xcrun simctl io "$UDID" recordVideo --codec h264 --force gestures/film.mp4 > gestures/film.log 2>&1 &
else
  # A frame a second: filmed without a pause, the camera slowed the finger it was filming.
  ( while :; do xcrun simctl io "$UDID" screenshot --type=jpeg "gestures/frames/$(date +%s)-$RANDOM.jpg" > /dev/null 2>&1; sleep 1; done ) &
fi
FILM=$!
# What holds the app whenever it stands still (`ScreenshotMode.watchForStalls`): twenty looks at most, a second each.
( n=0
  while [ $n -lt 20 ]; do
    HOME_DIR=$(xcrun simctl get_app_container "$UDID" app.khatmatalbait.ios data 2> /dev/null)
    if [ -n "$HOME_DIR" ] && [ -e "$HOME_DIR/tmp/stalled" ]; then
      PID=$(pgrep -f 'KhatmatAlBait.app/KhatmatAlBait' | head -1); n=$((n + 1))
      [ -n "$PID" ] && sudo sample "$PID" 1 5 -mayDie -file "gestures/stall-$(date +%s).txt" > /dev/null 2>&1
      sleep 3
    fi
    sleep 1
  done ) &
TRAP=$!
press() { xcodebuild test-without-building -xctestrun products/*.xctestrun -destination "id=$UDID" $ONLY $AGAIN > gestures/test.log 2>&1; }
press
CODE=$?
# Sometimes the finger itself never starts («Timed out waiting for AX loaded»; three machines within an hour, 26 Dec 2026), and
# nothing has been tested: the phone is started afresh, and once more. A test that ran and failed is never pressed again here.
if [ "$SLOW" != true ] && ! grep -q "Test Case .*started" gestures/test.log; then
  echo "::warning::the finger never started; the phone is started afresh for one more try"
  mv gestures/test.log gestures/test-never-started.log
  xcrun simctl shutdown "$UDID"
  xcrun simctl bootstatus "$UDID" -b
  press
  CODE=$?
fi
kill $TRAP $SLOWS
# Stopped any harder, a film has no end and won't open. But it has a minute: once the recorder never came back, and the machine
# stood an hour with the tests long done. What it had written (`film.mp4.sb-…`) can still be read, with the head of another film.
if [ "$SLOW" = true ]; then kill -INT $FILM; ( sleep 60; kill -9 $FILM 2> /dev/null ) & wait $FILM; else kill $FILM; fi
sudo chmod a+r gestures/stall-*.txt 2> /dev/null
xcrun simctl spawn "$UDID" log show --last 2h --style compact --predicate 'category == "swipe"' > gestures/app.log 2>&1 || true
RAN=$(grep -cE "Test Case .*started" gestures/test.log); WANT=$(echo "$ONLY" | wc -l)
[ "$RAN" -ge "$WANT" ] || { echo "::error::only $RAN of $WANT tests ran"; CODE=1; }
grep -E "Test Case .*(started|passed|failed)|error:|Executed" gestures/test.log | tail -90
exit $CODE
