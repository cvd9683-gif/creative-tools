#!/bin/bash
# Builds Derby.app, installs it as /Applications/Derby.app and opens it (zip in build/). Run from anywhere:  bash ai-companion/desktop/Derby/build.sh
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
# the lane riders: <service>-working.png and <service>-your-turn.png (design/riders/)
mkdir -p "$APP/Contents/Resources/riders"
for s in claude chatgpt grok gemini other; do
  cp "$ROOT/design/riders/$s-your-turn.png" "$ROOT/design/riders/$s-gallop-"[1-4].png "$APP/Contents/Resources/riders/"
done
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
  <key>NSAppleEventsUsageDescription</key><string>Derby brings the Terminal tab your chat runs in to the front when you press ↗. It never types there.</string>
  <key>DerbyRoot</key><string>$ROOT</string>
</dict></plist>
PLIST

# Ad-hoc signature: enough to run locally and for Start at login. By default macOS ties an ad-hoc app's
# Accessibility grant to this exact build's code hash, so every rebuild lost it (Dec 4). Naming the app by its
# bundle id as the designated requirement lets one grant carry over to later builds.
BID="${DERBY_BUNDLE_ID:-app.derby.mac}"
codesign --force --sign - -r="designated => identifier \"$BID\"" "$APP"
echo "Built $APP"

# The real build installs itself, so there's only ever one Derby: quit the running one, copy into /Applications,
# open that. A zip for another Mac or account stays in build/. Test builds (DERBY_OUT, DERBY_BUNDLE_ID) and
# DERBY_NO_INSTALL=1 stop here.
if [ -n "${DERBY_OUT:-}" ] || [ -n "${DERBY_BUNDLE_ID:-}" ] || [ "${DERBY_NO_INSTALL:-}" = 1 ]; then exit 0; fi
rm -f "$HERE/build/Derby.zip"
ditto -c -k --keepParent "$APP" "$HERE/build/Derby.zip"
# only the Mac app: the iPhone Derby in the Simulator is also a process named Derby
if pgrep -qf "Derby.app/Contents/MacOS/Derby"; then
  osascript -e 'tell application id "app.derby.mac" to quit' >/dev/null 2>&1 || true
  for _ in $(seq 1 40); do pgrep -qf "Derby.app/Contents/MacOS/Derby" || break; sleep 0.25; done
  if pgrep -qf "Derby.app/Contents/MacOS/Derby"; then echo "Derby didn't quit, so it wasn't replaced. Quit it and run this again."; exit 1; fi
fi
rm -rf /Applications/Derby.app
ditto "$APP" /Applications/Derby.app
# drop the build copy, so Spotlight and the Dock only know the one in /Applications
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP" >/dev/null 2>&1 || true
rm -rf "$APP"
# Dec 4: one open, right after the old copy quit, came back fine but nothing started. Check, and try once more.
running() { pgrep -qf "Applications/Derby.app/Contents/MacOS/Derby"; }
for attempt in 1 2; do
  open /Applications/Derby.app
  for _ in $(seq 1 40); do running && break; sleep 0.25; done
  running && break
  sleep 1
done
if running; then echo "Installed /Applications/Derby.app and opened it"
else echo "Installed /Applications/Derby.app, but it didn't open. Open it from Applications."; exit 1; fi
