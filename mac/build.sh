#!/bin/zsh
# Build the universal desktop app using only the macOS SDK and system tools.
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
stage="$(mktemp -d build/stage.XXXXXX)"
trap 'rm -rf -- "$stage"' EXIT
app="$stage/InkyPaw.app"
macos="$app/Contents/MacOS"
resources="$app/Contents/Resources"
mkdir -p "$macos" "$resources/audio" "$stage/AppIcon.iconset"
cp Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
cp ../shared/audio/{call-{1..4},mew-{1,2},drop,fall,pat,pats,purr,roll,rub,sleep}.mp3 "$resources/audio/"
cp ../LICENSE ../shared/CREDITS.md "$resources/"
swift Tools/Icon.swift "$stage/AppIcon.iconset"
iconutil -c icns "$stage/AppIcon.iconset" -o "$resources/AppIcon.icns"
for arch in arm64 x86_64; do
    swiftc -target "$arch-apple-macos14.0" -module-name InkyPaw -swift-version 5 \
      -O -whole-module-optimization -file-prefix-map "$PWD"=. -debug-prefix-map "$PWD"=. \
      Sources/*.swift -o "$stage/InkyPaw-$arch"
done
lipo -create "$stage/InkyPaw-arm64" "$stage/InkyPaw-x86_64" -output "$macos/InkyPaw"
lipo "$macos/InkyPaw" -verify_arch arm64
lipo "$macos/InkyPaw" -verify_arch x86_64
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --all-architectures "$app"
archive=InkyPaw-macOS-universal.zip
ditto -c -k --norsrc --keepParent "$app" "$stage/$archive"
ditto -xk "$stage/$archive" "$stage/extracted"
codesign --verify --strict --all-architectures "$stage/extracted/InkyPaw.app"
if [[ -e build/InkyPaw.app ]]; then mv build/InkyPaw.app "$stage/previous.app"; fi
mv "$app" build/
mv "$stage/$archive" "build/$archive"
shasum -a 256 "build/$archive"
