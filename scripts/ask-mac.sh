#!/bin/bash
# Runs the full check on the fast Mac (.circleci/config.yml): what is committed here, plus one commit saying what to
# do, pushed to the branch `mac`. The checkout itself isn't touched. Prints the commit asked for.
#   scripts/ask-mac.sh "home reader; small: home" [TESTS=Pressing] [PHONE=1] [SMOOTH=1] [XCODE=27.3]
# TESTS=none leaves the robot finger out; by default every test runs. XCODE picks another version of it, and with it
# the newest iOS that version has.
set -e
SCREENS=$1; [ $# -eq 0 ] || shift
ASK=$({ printf 'SCREENS=%q\n' "$SCREENS"; for x in "$@"; do printf '%s=%q\n' "${x%%=*}" "${x#*=}"; done; } | git hash-object -w --stdin)
export GIT_INDEX_FILE=$(mktemp -d)/index
git read-tree HEAD
git update-index --add --cacheinfo "100644,$ASK,ask.env"
for x in "$@"; do
  [ "${x%%=*}" = XCODE ] || continue
  CONFIG=$(git show HEAD:.circleci/config.yml | sed "s/xcode: \"[^\"]*\"/xcode: \"${x#*=}\"/" | git hash-object -w --stdin)
  git update-index --cacheinfo "100644,$CONFIG,.circleci/config.yml"
done
COMMIT=$(git commit-tree "$(git write-tree)" -p HEAD -m "Ask the fast Mac")
git push -qf origin "$COMMIT:refs/heads/mac"
echo "$COMMIT"
