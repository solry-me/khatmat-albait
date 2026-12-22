#!/usr/bin/env bash
# Regenerates KhatmatAlBait.xcodeproj from project.yml on Linux, using XcodeGen built in Docker.
# On a Mac, just run `xcodegen` instead.
set -euo pipefail
cd "$(dirname "$0")/.."
# Kept outside /tmp, which a restart clears (building it takes a few minutes).
TOOLS="${XDG_CACHE_HOME:-$HOME/.cache}/khatmat-tools"
XG="$TOOLS/XcodeGen/.build/release/xcodegen"
if [ ! -x "$XG" ]; then
  mkdir -p "$TOOLS"
  [ -d "$TOOLS/XcodeGen" ] || git clone -q --depth 1 https://github.com/yonaskolb/XcodeGen.git "$TOOLS/XcodeGen"
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$TOOLS":/w -w /w/XcodeGen swift:6.2-noble swift build -c release --product xcodegen
fi
# XcodeGen finds its SettingPresets relative to where it was compiled (/w/XcodeGen), so mount it there.
# `gen-project.sh lock` generates the project with the Screen Time lock (project.lock.yml).
SPEC=project.yml
[ "${1:-}" = "lock" ] && SPEC=project.lock.yml
docker run --rm -e USER=builder -e LOGNAME=builder -v "$PWD":/p -v "$TOOLS":/w -w /p swift:6.2-noble /w/XcodeGen/.build/release/xcodegen generate --spec "$SPEC"
sudo chown -R "$(id -u):$(id -g)" KhatmatAlBait.xcodeproj 2>/dev/null || true
