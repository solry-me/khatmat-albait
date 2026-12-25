#!/bin/bash
# The WirdCore tests in Docker, for a computer without a Mac. The build is kept in ~/.cache/wcb, so a second
# run is quick. Arguments go to `swift test`:
#   scripts/core-test.sh --filter Insights
# `Shared` stands where the links among the tests look for it.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD="${XDG_CACHE_HOME:-$HOME/.cache}/wcb"
mkdir -p "$BUILD"
exec docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD/Packages/WirdCore":/src -v "$PWD/Shared":/Shared:ro -v "$BUILD":/wcb -w /src \
  swift:6.2-noble swift test --scratch-path /wcb "$@" 2>&1
