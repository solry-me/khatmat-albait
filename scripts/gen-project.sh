#!/usr/bin/env bash
# Regenerates KhatmatAlBait.xcodeproj from project.yml on Linux, using XcodeGen built in Docker.
# On a Mac, just run `xcodegen` instead.
set -euo pipefail
cd "$(dirname "$0")/.."
XG=/tmp/tools/XcodeGen/.build/release/xcodegen
if [ ! -x "$XG" ]; then
  mkdir -p /tmp/tools && git clone -q --depth 1 https://github.com/yonaskolb/XcodeGen.git /tmp/tools/XcodeGen
  docker run --rm -v /tmp/tools:/w -w /w/XcodeGen swift:6.2-noble swift build -c release --product xcodegen
fi
# XcodeGen finds its SettingPresets relative to where it was compiled (/w/XcodeGen), so mount it there.
# `gen-project.sh lock` generates the project with the Screen Time lock (project.lock.yml).
SPEC=project.yml
[ "${1:-}" = "lock" ] && SPEC=project.lock.yml
docker run --rm -e USER=builder -e LOGNAME=builder -v "$PWD":/p -v /tmp/tools:/w -w /p swift:6.2-noble /w/XcodeGen/.build/release/xcodegen generate --spec "$SPEC"
sudo chown -R "$(id -u):$(id -g)" KhatmatAlBait.xcodeproj 2>/dev/null || true
