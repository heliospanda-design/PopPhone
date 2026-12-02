#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/PopPhone.app"

rm -rf "$BUILD_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Generate AppIcon.icns if missing
if [[ ! -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
  swift "$ROOT_DIR/scripts/generate-icon.swift" "$BUILD_DIR/AppIcon.iconset"
  iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$ROOT_DIR/Resources/AppIcon.icns"
  rm -rf "$BUILD_DIR/AppIcon.iconset"
fi

cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

SOURCES=(
  "$ROOT_DIR/Sources/Models.swift"
  "$ROOT_DIR/Sources/HandsetEngine.swift"
  "$ROOT_DIR/Sources/ZuneViews.swift"
  "$ROOT_DIR/Sources/AppMain.swift"
)

FRAMEWORKS=(
  -framework Cocoa
  -framework SwiftUI
  -framework Carbon
  -framework CoreAudio
  -framework IOKit
  -framework ApplicationServices
  -framework UniformTypeIdentifiers
)

echo "==> Compiling arm64 slice..."
swiftc -O -target arm64-apple-macos13.0 "${SOURCES[@]}" "${FRAMEWORKS[@]}" -o "$BUILD_DIR/PopPhone-arm64"

echo "==> Compiling x86_64 slice..."
swiftc -O -target x86_64-apple-macos13.0 "${SOURCES[@]}" "${FRAMEWORKS[@]}" -o "$BUILD_DIR/PopPhone-x86_64"

echo "==> Creating Universal Binary..."
lipo -create -output "$APP_BUNDLE/Contents/MacOS/PopPhone" \
  "$BUILD_DIR/PopPhone-arm64" \
  "$BUILD_DIR/PopPhone-x86_64"
rm -f "$BUILD_DIR/PopPhone-arm64" "$BUILD_DIR/PopPhone-x86_64"

codesign --force --deep --sign - --identifier "com.heliospanda.PopPhone" "$APP_BUNDLE"

ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$BUILD_DIR/PopPhone-macOS-Universal.zip"
echo "==> Done! App bundle: $APP_BUNDLE"
echo "==> Release archive: $BUILD_DIR/PopPhone-macOS-Universal.zip"
