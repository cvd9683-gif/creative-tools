#!/bin/bash
# Makes build/Derby.pkg: a double-click installer for people who aren't developers (user test, Dec 7).
# An app opened from a download is quarantined, and an app signed only on this Mac then shows as "damaged".
# Files put in place by the macOS Installer aren't quarantined, so the app opens normally. The installer itself
# isn't signed yet, so macOS asks once: System Settings › Privacy & Security › Open Anyway.
# Run after build.sh (it packs /Applications/Derby.app):  bash ai-companion/desktop/Derby/build-pkg.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/build"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/derby-pkg.XXXXXXXX")"
trap 'rm -rf "$WORK"' EXIT
# The fresh build if it's there (once Derby was installed by this .pkg, build.sh can't replace /Applications/Derby.app)
SRC="$OUT/Derby.app"; [ -d "$SRC" ] || SRC=/Applications/Derby.app
[ -d "$SRC" ] || { echo "build-pkg.sh: run build.sh first"; exit 1; }

mkdir -p "$WORK/root" "$WORK/scripts" "$OUT"
ditto "$SRC" "$WORK/root/Derby.app"

# Quit a Derby that's running, so it can be replaced (only the Mac app, not the iPhone one in the Simulator).
cat > "$WORK/scripts/preinstall" <<'SH'
#!/bin/bash
pkill -f "/Applications/Derby.app/Contents/MacOS/Derby" 2>/dev/null || true
sleep 1
exit 0
SH
# Open Derby for the person at the screen when the install finishes.
cat > "$WORK/scripts/postinstall" <<'SH'
#!/bin/bash
who="$(stat -f%Su /dev/console)"
if [ -n "$who" ] && [ "$who" != "root" ]; then sudo -u "$who" open /Applications/Derby.app || true; fi
exit 0
SH
chmod +x "$WORK/scripts/preinstall" "$WORK/scripts/postinstall"

# Always install to /Applications, even if another Derby.app exists somewhere else on the Mac.
pkgbuild --analyze --root "$WORK/root" "$WORK/component.plist" >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO "$WORK/component.plist"

rm -f "$OUT/Derby.pkg"
pkgbuild --root "$WORK/root" --component-plist "$WORK/component.plist" --install-location /Applications \
  --scripts "$WORK/scripts" --identifier app.derby.mac.pkg --version 0.1 "$OUT/Derby.pkg" >/dev/null
echo "Built $OUT/Derby.pkg ($(du -h "$OUT/Derby.pkg" | cut -f1))"
