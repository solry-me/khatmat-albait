#!/bin/bash
# Picks and boots the simulator for the shots (DEVICE: pro, small, max) and sets TEXT_SIZE.
set -eo pipefail
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,os,re,sys
d=json.load(sys.stdin)["devices"]
want=os.environ.get("DEVICE","pro")
best=None
for rt,devs in d.items():
    if "iOS" not in rt: continue
    for x in devs:
        name=x["name"]
        if not name.startswith("iPhone"): continue
        if want=="small":
            # The smallest screen first: SE (4.7"), then mini, then the e models.
            fit=3 if "SE" in name else 2 if "mini" in name else 1 if re.fullmatch(r"iPhone \d+e", name) else 0
        elif want=="max":
            fit=1 if re.fullmatch(r"iPhone \d+ Pro Max", name) else 0
        else:
            # A numbered iPhone Pro (not Max) first, so every run shoots the same 6.3"
            # screen (1206x2622); among those the newest runtime. Odd models (Duo, Air,
            # e) only if nothing else is installed.
            fit=1 if re.fullmatch(r"iPhone \d+ Pro", name) else 0
        score=(fit, rt, name)
        if best is None or score>best[0]: best=(score,x["udid"],name,rt)
print(best[1]); print(best[2]+" / "+best[3], file=sys.stderr)')
echo "udid=$UDID" >> "$GITHUB_OUTPUT"
xcrun simctl boot "$UDID" || true
if [ "$TEXT_SIZE" != "default" ]; then
  xcrun simctl ui "$UDID" content_size "$TEXT_SIZE" || echo "::warning::could not set text size $TEXT_SIZE"
fi
