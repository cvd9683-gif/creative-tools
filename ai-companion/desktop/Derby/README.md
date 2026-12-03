# Derby for Mac

A small black horse button you can drag anywhere on screen. Hover it to open the full Derby window beside it; click it to keep the window open. Swift package (SwiftUI + AppKit), macOS 14+.

```bash
bash ai-companion/desktop/Derby/build.sh      # builds desktop/Derby/build/Derby.app
open ai-companion/desktop/Derby/build/Derby.app
```

- **Hub:** on launch Derby uses a hub already listening on 127.0.0.1:47800, or starts `node hub/server.mjs` itself (log in `~/.derby/hub.log`) and stops it on quit. Node is found through your login shell (nvm etc.), and each candidate must actually run.
- **Button:** a non-activating floating panel (never takes focus). The horse gallops while a chat works, stands at a lit yellow bulb when one is your turn, with one pulse and the bell. Drag to move; the spot is remembered. Starts in the bottom-right corner.
- **Window:** the hub page (`/?mac=1`) in a floating panel beside the button: lawn, receipts, status line, End session. Opens on hover, closes 0.4 s after the pointer leaves, unless you clicked the button (pinned) or clicked into the window (it has focus).
- **Menu bar (checkered flag):** Show full lawn (the hub page in a window), Connect Claude Code (runs the hook installer with `--write`), Start at login, Quit.
- The `ai-companion` folder is baked into `Info.plist` (`DerbyRoot`) at build time; `DERBY_ROOT` overrides it.
- The horse is generated from the design system: `python3 desktop/Derby/gen-horse.py` from `ai-companion/` after the horse changes.

| File | What |
| --- | --- |
| `Sources/Derby/main.swift` | App delegate, menu bar item |
| `Hub.swift` | Starts/stops the hub, follows `/api/events`, End / Open / seen |
| `Launcher.swift` | The button: drag, hover, pin, pulse, placing the window. `DERBY_FORCE=open` opens the window pinned at launch |
| `LawnPanel.swift` | The full Derby window: the hub page (`/?mac=1`) in a WKWebView |
| `Horse.swift`, `HorseGeo.swift` | The horse and bulb, drawn natively |
| `Bell.swift` | The finish bell (design/sound/sound.md), synthesized at launch |
| `Model.swift` | Lane model, colours (dark tokens), fonts |
