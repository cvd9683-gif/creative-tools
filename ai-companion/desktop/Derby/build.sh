#!/bin/bash
# Builds Derby.app into desktop/Derby/build/. Run from anywhere:  bash ai-companion/desktop/Derby/build.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"          # ai-companion/, where hub/server.mjs lives
APP="$HERE/build/Derby.app"

cd "$HERE"
swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/fonts"
cp "$(swift build -c release --show-bin-path)/Derby" "$APP/Contents/MacOS/Derby"
cp "$ROOT"/design/fonts/BigShoulders-Variable.woff2 "$ROOT"/design/fonts/AtkinsonHyperlegibleNext-Variable.woff2 "$APP/Contents/Resources/fonts/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Derby</string>
  <key>CFBundleDisplayName</key><string>Derby</string>
  <key>CFBundleIdentifier</key><string>app.derby.mac</string>
  <key>CFBundleExecutable</key><string>Derby</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>DerbyRoot</key><string>$ROOT</string>
</dict></plist>
PLIST

# Ad-hoc signature: enough to run locally and for Start at login.
codesign --force --sign - "$APP"
echo "Built $APP"
