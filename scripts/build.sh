#!/bin/zsh
# Build script for MyNotch — Dynamic Island for Mac
set -e
export SOLAI_LOCAL=1
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
BUILD="$ROOT/build"
APP="$BUILD/MyNotch.app"


echo "==> Cleaning"
rm -rf "$BUILD"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Building MediaRemote adapter helper"
ADAPTER="$ROOT/third_party/mediaremote-adapter"
if [ ! -f "$ADAPTER/CMakeLists.txt" ]; then
  git -C "$ROOT" submodule update --init --recursive
fi
STAGE_ADAPTER="$ROOT/assets/adapter"
mkdir -p "$STAGE_ADAPTER"
if [ ! -d "$ADAPTER/build/MediaRemoteAdapter.framework" ]; then
  ( cd "$ADAPTER" && mkdir -p build && cd build \
    && cmake .. -DCMAKE_BUILD_TYPE=Release > /dev/null \
    && cmake --build . > /dev/null )
fi
cp "$ADAPTER/bin/mediaremote-adapter.pl" "$STAGE_ADAPTER/"
cp -R "$ADAPTER/build/MediaRemoteAdapter.framework" "$STAGE_ADAPTER/"
cp "$ADAPTER/build/MediaRemoteAdapterTestClient" "$STAGE_ADAPTER/"

echo "==> Compiling Swift"
# This edition never links the upstream analytics client.
setopt extended_glob
SOURCES=("$ROOT"/src/(*~Stats).swift)
ARCHS=(arm64 x86_64)
if [[ "$SOLAI_LOCAL" == 1 ]]; then ARCHS=("$(uname -m)"); fi
for ARCH in "${ARCHS[@]}"; do
  swiftc -j 6 -O -swift-version 5 -module-name MyNotch \
    -target "$ARCH-apple-macosx14.0" \
    -o "$BUILD/MyNotch-$ARCH" "${SOURCES[@]}"
  strip -STx "$BUILD/MyNotch-$ARCH"   # debug names only; takes about 2 MB off the download
done
if [[ "$SOLAI_LOCAL" == 1 ]]; then
  cp "$BUILD/MyNotch-$(uname -m)" "$APP/Contents/MacOS/MyNotch"
else
  lipo -create "$BUILD/MyNotch-arm64" "$BUILD/MyNotch-x86_64" -output "$APP/Contents/MacOS/MyNotch"
fi

echo "==> Generating app icon"
ICONSET="$BUILD/AppIcon.iconset"
mkdir -p "$ICONSET"
swift "$ROOT/scripts/solai_icon.swift" "$BUILD/SolaiIcon.png"
for spec in 16:icon_16x16 32:icon_16x16@2x 32:icon_32x32 64:icon_32x32@2x 128:icon_128x128 256:icon_128x128@2x 256:icon_256x256 512:icon_256x256@2x 512:icon_512x512 1024:icon_512x512@2x; do
  sips -z ${spec%%:*} ${spec%%:*} "$BUILD/SolaiIcon.png" --out "$ICONSET/${spec##*:}.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "==> Writing Info.plist"
cp "$ROOT/assets/Info.plist" "$APP/Contents/Info.plist"
if [[ -n "${UPDATE_REPOSITORY:-}" ]]; then /usr/libexec/PlistBuddy -c "Set :SolaiUpdateRepository $UPDATE_REPOSITORY" "$APP/Contents/Info.plist"; fi
if [[ -n "${UPDATE_PUBLIC_KEY:-}" ]]; then /usr/libexec/PlistBuddy -c "Set :SolaiUpdatePublicKey $UPDATE_PUBLIC_KEY" "$APP/Contents/Info.plist"; fi
if [[ -n "${RELEASE_VERSION:-}" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $RELEASE_VERSION" "$APP/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $RELEASE_VERSION" "$APP/Contents/Info.plist"
fi
cp -R "$ROOT/assets/es.lproj" "$ROOT/assets/en.lproj" "$APP/Contents/Resources/"
plutil -lint "$APP/Contents/Info.plist" "$APP"/Contents/Resources/*.lproj/*.strings

echo "==> Bundling MediaRemote adapter"
cp "$STAGE_ADAPTER/mediaremote-adapter.pl" "$APP/Contents/Resources/"
cp -R "$STAGE_ADAPTER/MediaRemoteAdapter.framework" "$APP/Contents/Resources/"
cp "$STAGE_ADAPTER/MediaRemoteAdapterTestClient" "$APP/Contents/Resources/"

cp "$ADAPTER/LICENSE" "$APP/Contents/Resources/MediaRemoteAdapter-LICENSE"
cp "$ROOT/third_party/skylight-reference/LICENSE" "$APP/Contents/Resources/SkyLightWindow-LICENSE"
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE"

echo "==> App Intents metadata"
if xcrun --find appintentsmetadataprocessor >/dev/null 2>&1; then
  zsh "$ROOT/scripts/intents.sh"
else
  echo "Native App Intents discovery requires full Xcode. mynotch:// Shortcuts actions remain available."
fi


echo "==> Code signing"
# Use a dedicated Solai signing identity for distribution, ad hoc for local builds.
if [[ -n "${SOLAI_SIGN_IDENTITY:-}" ]]; then
  codesign --force --options runtime --sign "$SOLAI_SIGN_IDENTITY" --timestamp "$APP/Contents/Resources/MediaRemoteAdapter.framework"
  codesign --force --options runtime --sign "$SOLAI_SIGN_IDENTITY" --timestamp "$APP/Contents/Resources/MediaRemoteAdapterTestClient"
  codesign --force --options runtime --entitlements "$ROOT/assets/MyNotch.entitlements" --sign "$SOLAI_SIGN_IDENTITY" --timestamp "$APP"
else
  for target in "$APP/Contents/Resources/MediaRemoteAdapter.framework" "$APP/Contents/Resources/MediaRemoteAdapterTestClient" "$APP"; do
    codesign --force --sign - --timestamp=none "$target"
  done
fi
codesign -v --deep "$APP"

if [[ -n "${SOLAI_NOTARY_PROFILE:-}" ]]; then
  echo "==> Notarizing app bundle"
  xcrun notarytool submit "$APP" --keychain-profile "$SOLAI_NOTARY_PROFILE" --wait
  xcrun stapler staple "$APP"
fi

echo "==> Building DMG"
DIST="$ROOT/dist"
STAGE="$DIST/stage"
rm -rf "$DIST"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/MyNotch.app"
ln -sfn /Applications "$STAGE/Applications"
cp "$ROOT/docs/Solai.md" "$STAGE/Primeros pasos.md"
hdiutil create -ov -volname "MyNotch" \
  -srcfolder "$STAGE" \
  -format UDZO \
  "$ROOT/MyNotch.dmg"
rm -rf "$STAGE"

if [[ -n "${SOLAI_NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$ROOT/MyNotch.dmg" --keychain-profile "$SOLAI_NOTARY_PROFILE" --wait
  xcrun stapler staple "$ROOT/MyNotch.dmg"
fi

echo "==> Done"
ls -lh "$ROOT/MyNotch.dmg"
