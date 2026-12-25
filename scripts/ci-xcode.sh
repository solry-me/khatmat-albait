#!/bin/bash
# Selects the newest Xcode 26 or later on the runner: Liquid Glass needs its SDK, and macos-15's default is still 16.4,
# which draws the old look.
XC=$(ls -d /Applications/Xcode_2[6-9]*.app 2> /dev/null | grep -v beta | sort -V | tail -1)
[ -n "$XC" ] || { echo "::error::no Xcode 26 or later on this Mac"; exit 1; }
sudo xcode-select -s "$XC"
xcodebuild -version
