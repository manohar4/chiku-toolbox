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
# App icon: generated at build time (no binary asset in the repo),
# then converted with macOS iconutil/sips when available.
if [ ! -f Assets/AppIcon.png ] && command -v python3 >/dev/null; then
  python3 scripts/make-icon.py Assets/AppIcon.png
fi
if [ -f Assets/AppIcon.png ] && command -v iconutil >/dev/null && command -v sips >/dev/null; then
  ICONSET="$(mktemp -d)/AppIcon.iconset"; mkdir -p "$ICONSET"
  for size in 16 32 64 128 256 512; do
    sips -z $size $size Assets/AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z $((size*2)) $((size*2)) Assets/AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns" || true
fi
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
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>NSMicrophoneUsageDescription</key><string>Record Audio tool records your microphone.</string>
    <key>NSSpeechRecognitionUsageDescription</key><string>Transcribe tool converts speech in your files to text on this Mac.</string>
</dict>
</plist>
PLIST
echo "Done: $APP"
echo "Open it with: open \"$APP\""
