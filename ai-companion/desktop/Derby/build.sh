#!/bin/bash
# Builds Derby.app into desktop/Derby/build/. Run from anywhere:  bash ai-companion/desktop/Derby/build.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"          # ai-companion/, where hub/server.mjs lives
APP="${DERBY_OUT:-$HERE/build}/Derby.app"   # DERBY_OUT=/some/dir builds a test copy without touching a running Derby

cd "$HERE"
swift build -c release

ICON_SOURCE="$ROOT/design/icon/derby-icon-1024.png"
ICON_TMP="$(mktemp -d "${TMPDIR:-/tmp}/derby-icon.XXXXXXXX")"
trap 'rm -rf "$ICON_TMP"' EXIT
ICONSET="$ICON_TMP/Derby.iconset"
mkdir "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$ICON_SOURCE" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  pixels=$((size * 2))
  sips -z "$pixels" "$pixels" "$ICON_SOURCE" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$ICON_TMP/Derby.icns"

rm -rf "$APP"
mkdir -p "$(dirname "$APP")"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/fonts"
cp "$ICON_TMP/Derby.icns" "$APP/Contents/Resources/Derby.icns"
cp "$(swift build -c release --show-bin-path)/Derby" "$APP/Contents/MacOS/Derby"
cp "$ROOT"/design/fonts/BigShoulders-Variable.woff2 "$ROOT"/design/fonts/AtkinsonHyperlegibleNext-Variable.woff2 "$APP/Contents/Resources/fonts/"

# Pack Node and the hub into the app, so it runs without the repo or a Node install (handoff 6.2c).
# Node: the one this shell builds with, checked to run (Homebrew's node on Cathy's Mac is broken).
NODE="$(command -v node || true)"
[ -n "$NODE" ] && "$NODE" --version >/dev/null 2>&1 || { echo "build.sh: no working node on PATH (use nvm's)"; exit 1; }
cp "$NODE" "$APP/Contents/Resources/node"
PACK="$APP/Contents/Resources/derby"
mkdir -p "$PACK"
cp "$ROOT/package.json" "$PACK/"            # "type": "module" for api/*.js
rsync -a --exclude '.DS_Store' "$ROOT/hub" "$ROOT/api" "$ROOT/extension" "$PACK/"
rsync -a --exclude '.DS_Store' "$ROOT/node_modules" "$PACK/"   # @anthropic-ai/sdk and what it needs
echo "Packed Node $("$NODE" --version) and the hub ($(du -sh "$APP" | cut -f1) app)"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Derby</string>
  <key>CFBundleDisplayName</key><string>Derby</string>
  <key>CFBundleIdentifier</key><string>${DERBY_BUNDLE_ID:-app.derby.mac}</string>
  <key>CFBundleExecutable</key><string>Derby</string>
  <key>CFBundleIconFile</key><string>Derby</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>DerbyRoot</key><string>$ROOT</string>
</dict></plist>
PLIST

# Ad-hoc signature: enough to run locally and for Start at login. By default macOS ties an ad-hoc app's
# Accessibility grant to this exact build's code hash, so every rebuild lost it (Dec 4). Naming the app by its
# bundle id as the designated requirement lets one grant carry over to later builds.
BID="${DERBY_BUNDLE_ID:-app.derby.mac}"
codesign --force --sign - -r="designated => identifier \"$BID\"" "$APP"
echo "Built $APP"
