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
  "$ROOT_DIR/Sources/UpdateManager.swift"
  "$ROOT_DIR/Sources/HandsetEngine.swift"
  "$ROOT_DIR/Sources/ZuneViews.swift"
  "$ROOT_DIR/Sources/AppMain.swift"
)

FRAMEWORKS=(
  -framework Cocoa
  -framework SwiftUI
  -framework Carbon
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

# Prefer a stable code signing identity so macOS Accessibility permissions survive updates.
# Run ./scripts/setup-local-signing.sh once to create "PopPhone Local Dev" in your login keychain.
SIGN_ID="${POPPHONE_SIGN_IDENTITY:-}"
if [[ -z "$SIGN_ID" ]]; then
  if security find-identity -p codesigning 2>/dev/null | grep -q '"PopPhone Local Dev"'; then
    SIGN_ID="PopPhone Local Dev"
  else
    SIGN_ID="-"
  fi
fi

echo "==> Signing with identity: $SIGN_ID"
if [[ "$SIGN_ID" == "-" ]]; then
  codesign --force --deep --sign - --identifier "com.heliospanda.PopPhone" "$APP_BUNDLE"
else
  codesign --force --deep --sign "$SIGN_ID" --identifier "com.heliospanda.PopPhone" "$APP_BUNDLE"
fi

ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$BUILD_DIR/PopPhone-macOS-Universal.zip"
echo "==> Done! App bundle: $APP_BUNDLE"
echo "==> Release archive: $BUILD_DIR/PopPhone-macOS-Universal.zip"
