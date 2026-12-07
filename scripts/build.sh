#!/bin/zsh
set -eu
cd "${0:A:h}/.."
# NOTE: the .app bundle is emitted into the dot-prefixed .build-direct dir on
# purpose. LaunchServices periodically rescans user-visible folders (Desktop,
# Downloads, Documents) and auto-registers any .app it finds — every rescan of
# build/ThaiFlow.app added a grayed-out ghost entry to the "Add Input Source"
# panel. Dot-directories are never scanned.
mkdir -p .build-direct/ThaiFlow.app/Contents/MacOS .build-direct/ThaiFlow.app/Contents/Resources
swiftc -swift-version 5 -O -parse-as-library -emit-module -emit-object -module-name ThaiFlowCore -target arm64-apple-macosx13.0 Sources/ThaiFlowCore/Session.swift -emit-module-path .build-direct/ThaiFlowCore.swiftmodule -o .build-direct/ThaiFlowCore.o
swiftc -swift-version 5 -O -target arm64-apple-macosx13.0 -I .build-direct Sources/ThaiFlow/*.swift .build-direct/ThaiFlowCore.o -o .build-direct/ThaiFlow.app/Contents/MacOS/ThaiFlow
swift scripts/generate-icons.swift .build-direct/ThaiFlow.app/Contents/Resources
cp Resources/Info.plist .build-direct/ThaiFlow.app/Contents/Info.plist
cp -R Resources/*.lproj .build-direct/ThaiFlow.app/Contents/Resources/ 2>/dev/null || true
codesign --force --sign - -r='designated => identifier "app.thaiflow.inputmethod.ThaiFlow"' --entitlements Resources/ThaiFlow.entitlements .build-direct/ThaiFlow.app
codesign --verify --strict .build-direct/ThaiFlow.app
printf 'Built: %s/.build-direct/ThaiFlow.app\n' "$PWD"
