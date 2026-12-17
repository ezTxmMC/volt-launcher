#!/usr/bin/env bash
# Packages the unified native VoltLauncher macOS binary into VoltLauncher.app, .zip, and .dmg.
#
# Usage: scripts/package-macos.sh <version> <binary> <out-dir>
set -euo pipefail

if [ "$#" -ne 3 ]; then
    echo "Usage: $0 <version> <binary> <out-dir>" >&2
    exit 1
fi

VERSION="${1#v}"
BINARY="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
mkdir -p "$3"
OUT_DIR="$(cd "$3" && pwd)"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

APP="$WORK/VoltLauncher.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BINARY" "$APP/Contents/MacOS/volt-launcher"
chmod 755 "$APP/Contents/MacOS/volt-launcher"
cp -R "$ROOT/public" "$APP/Contents/MacOS/public"
cp -R "$ROOT/news" "$APP/Contents/MacOS/news"
cp "$ROOT/packaging/macos/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

SHORT_VER="${VERSION%%-*}"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>VoltLauncher</string>
    <key>CFBundleDisplayName</key>
    <string>VoltLauncher</string>
    <key>CFBundleIdentifier</key>
    <string>dev.voltlauncher.app</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>CFBundleShortVersionString</key>
    <string>${SHORT_VER}</string>
    <key>CFBundleExecutable</key>
    <string>volt-launcher</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
</dict>
</plist>
EOF

# Ad-hoc sign so Apple Silicon macOS accepts the bundle locally.
codesign --force --deep --sign - "$APP"

ZIP_NAME="VoltLauncher-${VERSION}-mac-arm64.zip"
DMG_NAME="VoltLauncher-${VERSION}-mac-arm64.dmg"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT_DIR/$ZIP_NAME"
echo "created $OUT_DIR/$ZIP_NAME"

DMG_STAGE="$WORK/dmg-stage"
mkdir -p "$DMG_STAGE"
cp -R "$APP" "$DMG_STAGE/VoltLauncher.app"
ln -s /Applications "$DMG_STAGE/Applications"

hdiutil create -volname "VoltLauncher" -srcfolder "$DMG_STAGE" -ov -format UDZO "$OUT_DIR/$DMG_NAME"
echo "created $OUT_DIR/$DMG_NAME"
