#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$ROOT_DIR/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Lings.app"
CONTENTS="$APP_DIR/Contents"
SRC_DIR="$ROOT_DIR/Sources/LingsMac"
ARCH="$(uname -m)"

echo "[1/3] Compiling LingsMac ($ARCH, Release -O)..."
rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"

SDK_PATH="$(xcrun --show-sdk-path)"
# On macOS 27 CommandLineTools without full Xcode, MacOSX27.2.sdk requires SwiftUIMacros plugin;
# fall back to MacOSX26.5.sdk if available and SwiftUIMacros plugin is absent.
if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ] && [ ! -f "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]; then
    SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi
echo "Using SDK: $SDK_PATH"

swiftc \
    -O \
    -whole-module-optimization \
    -parse-as-library \
    -swift-version 5 \
    -target "${ARCH}-apple-macosx13.0" \
    -sdk "$SDK_PATH" \
    "$SRC_DIR"/*.swift \
    -lsqlite3 \
    -framework AppKit \
    -framework SwiftUI \
    -framework AVFoundation \
    -framework AudioToolbox \
    -o "$CONTENTS/MacOS/Lings"

echo "[2/3] Assembling Lings.app bundle..."
chmod +x "$CONTENTS/MacOS/Lings"

if [ -f "$REPO_ROOT/src-tauri/icons/icon.icns" ]; then
    cp "$REPO_ROOT/src-tauri/icons/icon.icns" "$CONTENTS/Resources/AppIcon.icns"
fi

cat > "$CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Lings</string>
    <key>CFBundleDisplayName</key>
    <string>Lings</string>
    <key>CFBundleIdentifier</key>
    <string>studio.lings.macos</string>
    <key>CFBundleVersion</key>
    <string>0.1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleExecutable</key>
    <string>Lings</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.music</string>
</dict>
</plist>
PLIST

echo "[3/3] Signing ad-hoc for local macOS launch..."
codesign --force --deep --sign - "$APP_DIR" 2>/dev/null || true

echo "Done! App bundle ready at: $APP_DIR"
ls -lh "$CONTENTS/MacOS/Lings"
du -sh "$APP_DIR"
