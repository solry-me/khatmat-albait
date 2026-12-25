#!/bin/bash
# Compiles the app for a real iPhone, unsigned, as a test copy: its own bundle id (a free Apple team can
# hold on to an id, and the real one is for the App Store), its own App Group (`AppGroup.id`; whoever
# signs it has to ask for that group, or the widgets have nothing to show: Apple gives App Groups to free teams too),
# and TEST_COPY, which shows the planned prices where there is no App Store to ask. Opened as usual it has no lock, like
# the App Store's; opened on a design screen (`-screenshot`) it plays the lock, so it is compiled with LOCK and keeps the
# icons a Release build leaves out. Leaves phone/KhatmatAlBait.app.tgz and its symbols.
set -eo pipefail
mkdir -p phone
sed -i '' 's/PRODUCT_BUNDLE_IDENTIFIER = app\.khatmatalbait\.ios/PRODUCT_BUNDLE_IDENTIFIER = app.khatmatalbait.test/' KhatmatAlBait.xcodeproj/project.pbxproj
xcodebuild -project KhatmatAlBait.xcodeproj -scheme KhatmatAlBait -configuration Release \
  -destination "generic/platform=iOS" -derivedDataPath build-phone \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO SWIFT_ACTIVE_COMPILATION_CONDITIONS="TEST_COPY LOCK" \
  EXCLUDED_SOURCE_FILE_NAMES= \
  DEBUG_INFORMATION_FORMAT=dwarf-with-dsym build > phone/build.log 2>&1 || { grep -E "error:" phone/build.log | sort -u | head -20; exit 1; }
grep -E "BUILD SUCCEEDED" phone/build.log
tar -czf phone/KhatmatAlBait.app.tgz -C build-phone/Build/Products/Release-iphoneos KhatmatAlBait.app
# What turns a crash or a profile from that phone back into names.
tar -czf phone/KhatmatAlBait.dSYM.tgz -C build-phone/Build/Products/Release-iphoneos KhatmatAlBait.app.dSYM
