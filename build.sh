#!/bin/bash
set -e
cd "$(dirname "$0")"
echo "Building Chiku Toolbox (release)..."
swift build -c release
BIN="$(swift build -c release --show-bin-path)/ChikuToolbox"
APP="Chiku Toolbox.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ChikuToolbox"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Chiku Toolbox</string>
    <key>CFBundleDisplayName</key><string>Chiku Toolbox</string>
    <key>CFBundleIdentifier</key><string>com.manohar.chikuttoolbox</string>
    <key>CFBundleVersion</key><string>1.0</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleExecutable</key><string>ChikuToolbox</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSMicrophoneUsageDescription</key><string>Record Audio tool records your microphone.</string>
    <key>NSSpeechRecognitionUsageDescription</key><string>Transcribe tool converts speech in your files to text on this Mac.</string>
</dict>
</plist>
PLIST
echo "Done: $APP"
echo "Open it with: open \"$APP\""
