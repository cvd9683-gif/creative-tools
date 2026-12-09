#!/bin/bash
# Copies what the iPhone app shares with the design system: the colour tokens and the lane riders.
# Run after design/tokens.json or design/riders/ change:  bash ai-companion/phone/sync-design.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; DESIGN="$HERE/../design"
cp "$DESIGN/tokens.json" "$HERE/Derby/tokens.json"
mkdir -p "$HERE/Derby/Riders"
for s in claude chatgpt grok gemini other; do cp "$DESIGN/riders/$s-your-turn.png" "$DESIGN/riders/$s-gallop-"[1-4].png "$HERE/Derby/Riders/"; done
echo "Copied tokens.json and $(ls "$HERE/Derby/Riders" | wc -l | tr -d ' ') rider frames"
