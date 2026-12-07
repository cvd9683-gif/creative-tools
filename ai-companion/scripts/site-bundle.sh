#!/bin/bash
# The download site, ready for Vercel (Cathy, Dec 7: "online … host it on vercel"). Copies site/ and only the design
# files it uses into one folder, adds the Mac app zip from the last build, and points the Download buttons at it.
# Nothing private goes in: no hub state, keys or chats. Run:  bash ai-companion/scripts/site-bundle.sh [out folder]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/site-dist}"
ZIP="$ROOT/desktop/Derby/build/Derby.zip"
[ -f "$ZIP" ] || { echo "No $ZIP. Run desktop/Derby/build.sh first."; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT/design/components" "$OUT/design/riders" "$OUT/extension/shared"
cp -R "$ROOT/site" "$OUT/site"
cp "$ROOT/design/tokens.css" "$OUT/design/"
cp -R "$ROOT/design/fonts" "$OUT/design/fonts"
cp "$ROOT/design/components/derby.js" "$ROOT/design/components/derby.css" "$OUT/design/components/"
cp "$ROOT"/design/riders/*-gallop-[1-4].png "$ROOT"/design/riders/*-working.png "$ROOT"/design/riders/*-your-turn.png "$OUT/design/riders/"   # the sprites only: the folder also holds screenshots of Cathy's screen
cp "$ROOT/extension/shared/bell.js" "$OUT/extension/shared/"
cp "$ZIP" "$OUT/Derby.zip"
sed -i '' 's#const DOWNLOAD_URL = "";#const DOWNLOAD_URL = "/Derby.zip";#' "$OUT/site/index.html"
grep -q 'DOWNLOAD_URL = "/Derby.zip"' "$OUT/site/index.html" || { echo "Couldn't point Download at the zip."; exit 1; }
cat > "$OUT/vercel.json" <<'JSON'
{
  "cleanUrls": true,
  "rewrites": [{ "source": "/", "destination": "/site/index.html" }],
  "headers": [{ "source": "/Derby.zip", "headers": [{ "key": "Content-Disposition", "value": "attachment; filename=Derby.zip" }] }]
}
JSON
echo "Ready in $OUT ($(du -sh "$OUT" | cut -f1)). Deploy:  cd \"$OUT\" && npx vercel deploy --prod"
