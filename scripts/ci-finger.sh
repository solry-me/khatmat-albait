#!/bin/bash
# The robot finger on simulator $UDID, filmed frame by frame. Runs part $PART of $PARTS of the tests in $TESTS
# (a file of Tests/Gestures; all of them if not said) whose names match $MATCH, each $TIMES times; or, with $PICK,
# its share of every test anywhere whose name or class matches it.
# Leaves gestures/ with the log, the frames and what the app itself saw of each swipe.
mkdir -p products gestures/frames
tar -xzf app.tgz -C products
names() { grep -hoE 'class [A-Za-z0-9]+: XCTestCase|func test[A-Za-z0-9_]+' "$@"; }
# Every PARTSth test, read from the file itself, so a new one is always in one part or another.
ONLY=$(names Tests/Gestures/${TESTS:-*.swift} | awk -v h="$PART" -v p="$PARTS" -v m="${MATCH:-.}" \
  '$1 == "class" {c = $2; sub(":", "", c); next} $2 ~ m && n++ % p == h {print "-only-testing:GestureTests/" c "/" $2}')
if [ -n "$PICK" ]; then
  # By test or by class (`GestureTests`, `ButtonTests`).
  picked() { names Tests/Gestures/*.swift | awk -v p="$1" \
    '$1 == "class" {c = $2; sub(":", "", c); next} c "/" $2 ~ p {print "-only-testing:GestureTests/" c "/" $2}'; }
  ONLY=$(picked "$PICK")
  # Shared out as well, unless there are fewer than machines: each used to do them all, half an hour of it (25 Dec 2026).
  [ "$(echo "$ONLY" | wc -l)" -ge "${PARTS:-1}" ] && ONLY=$(echo "$ONLY" | awk -v h="${PART:-0}" -v p="${PARTS:-1}" '(NR - 1) % p == h')
  # A word that names nothing went unnoticed beside others that did, and a round without a single swipe looked passed
  # (24 Dec 2026).
  case "$PICK" in *[\(\[]*) ;; *)
    IFS='|' read -ra WORDS <<< "$PICK"
    for w in "${WORDS[@]}"; do [ -n "$(picked "$w")" ] || { echo "::error::no test is called $w"; exit 1; }; done ;;
  esac
fi
[ -n "$ONLY" ] || { echo "no tests found"; exit 1; }
echo "$ONLY"
# xcodebuild refuses "once" as a number of repetitions.
AGAIN=""; [ "${TIMES:-1}" -gt 1 ] && AGAIN="-test-iterations $TIMES"
# A frame a second: filmed without a pause, the camera slowed the finger it was filming.
( while :; do xcrun simctl io "$UDID" screenshot --type=jpeg "gestures/frames/$(date +%s)-$RANDOM.jpg" > /dev/null 2>&1; sleep 1; done ) &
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
xcodebuild test-without-building -xctestrun products/*.xctestrun -destination "id=$UDID" $ONLY $AGAIN > gestures/test.log 2>&1
CODE=$?
kill $FILM $TRAP
sudo chmod a+r gestures/stall-*.txt 2> /dev/null
xcrun simctl spawn "$UDID" log show --last 2h --style compact --predicate 'category == "swipe"' > gestures/app.log 2>&1 || true
RAN=$(grep -cE "Test Case .*started" gestures/test.log); WANT=$(echo "$ONLY" | wc -l)
[ "$RAN" -ge "$WANT" ] || { echo "::error::only $RAN of $WANT tests ran"; CODE=1; }
grep -E "Test Case .*(started|passed|failed)|error:|Executed" gestures/test.log | tail -90
exit $CODE
