#!/bin/zsh
set -eu
setopt extended_glob
cd "$(dirname "$0")/.."
ROOT="$PWD"
BUILD="${1:-$ROOT/build}"
OUTPUT="$BUILD/MyNotch.app/Contents/Resources"
# Swift const values let Xcode extract App Shortcuts without relying on a stripped executable.
print -r -- '["AppIntent", "AppShortcutsProvider", "AppEntity", "AppEnum"]' > "$BUILD/protocols.json"
printf '%s\n' "$ROOT"/src/(*~Stats).swift > "$BUILD/sources.list"
printf '%s\n' "$BUILD/Activities.swiftconstvalues" > "$BUILD/constants.list"
sdk="$(xcrun --show-sdk-path)"
arch="$(uname -m)"
host="$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host"
swiftc -frontend -typecheck -module-name MyNotch -swift-version 5 -sdk "$sdk" \
  -target "$arch-apple-macosx14.0" -primary-file "$ROOT/src/Activities.swift" "$ROOT"/src/(*~Activities~Stats).swift \
  -plugin-path "$host/plugins" -in-process-plugin-server-path "$host/libSwiftInProcPluginServer.dylib" \
  -const-gather-protocols-file "$BUILD/protocols.json" \
  -emit-const-values-path "$BUILD/Activities.swiftconstvalues"
xcrun appintentsmetadataprocessor --module-name MyNotch --platform-family macOS \
  --deployment-target 14.0 --target-triple "$arch-apple-macosx14.0" \
  --sdk-root "$sdk" --toolchain-dir "$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain" \
  --xcode-version "$(xcodebuild -version | awk '/Build version/{print $3}')" \
  --source-file-list "$BUILD/sources.list" --swift-const-vals-list "$BUILD/constants.list" \
  --output "$OUTPUT"
