# Derby for Mac

The island at the top of the screen. Swift package (SwiftUI + AppKit), macOS 14+.

```bash
bash ai-companion/desktop/Derby/build.sh      # builds desktop/Derby/build/Derby.app
open ai-companion/desktop/Derby/build/Derby.app
```

- **Hub:** on launch Derby uses a hub already listening on 127.0.0.1:47800, or starts `node hub/server.mjs` itself (log in `~/.derby/hub.log`) and stops it on quit. Node is found through your login shell (nvm etc.), and each candidate must actually run.
- **Island:** a non-activating panel at the notch (or under the menu bar). Ignores clicks except while expanded, so the menu bar under it keeps working. Hover to expand into the real lawn (the hub page in island mode).
- **Menu bar (checkered flag):** Show full lawn (the hub page in a window), Connect Claude Code (runs the hook installer with `--write`), Start at login, Quit.
- The `ai-companion` folder is baked into `Info.plist` (`DerbyRoot`) at build time; `DERBY_ROOT` overrides it.
- The horse is generated from the design system: `python3 desktop/Derby/gen-horse.py` from `ai-companion/` after the horse changes.

| File | What |
| --- | --- |
| `Sources/Derby/main.swift` | App delegate, menu bar item, full-lawn window |
| `Hub.swift` | Starts/stops the hub, follows `/api/events`, End / Open / seen |
| `Island.swift` | Panel, placement, hover, compact view, pulse. `DERBY_FORCE=compact\|expanded` pins the state for screenshots |
| `LawnWeb.swift` | The expanded island: the hub page (`/?island=1`) in a WKWebView |
| `Horse.swift`, `HorseGeo.swift` | The horse and bulb, drawn natively |
| `Bell.swift` | The finish bell (design/sound/sound.md), synthesized at launch |
| `Model.swift` | Lane model, colours (dark tokens), fonts |
