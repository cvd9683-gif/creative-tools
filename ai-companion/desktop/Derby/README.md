# Derby for Mac

A small black horse button you can drag anywhere on screen. Click it to open the full Derby window beside it; click again to close it. Swift package (SwiftUI + AppKit), macOS 14+.

```bash
bash ai-companion/desktop/Derby/build.sh      # builds desktop/Derby/build/Derby.app
open ai-companion/desktop/Derby/build/Derby.app
```

- **Hub:** on launch Derby uses a hub already listening on 127.0.0.1:47800, or starts `hub/server.mjs` itself (log in `~/.derby/hub.log`) and stops it when you quit from the menu. `build.sh` packs Node (the one on your PATH when you build) and `hub/`, `api/`, `extension/`, `node_modules/` into `Contents/Resources`, so the app runs without the repo or a Node install. **Rebuild after hub or page changes** for the app's own hub to pick them up. Without a packed copy it falls back to Node from your login shell.
- **Button:** a non-activating floating panel (never takes focus). Horse = the AI: it gallops while any chat works. One pill that never changes shape or size, with two fixed slots. Left, the horse: it gallops while any chat works and stands when none does. Right, the bulb: dark when nobody's waiting, lit yellow with the count when chats are your turn (the count's width is always kept). One pulse when the bulb lights, and the bell when a chat finishes. The whole pill dims when there are no chats. Reduce Motion: no gallop, three silk ticks for "running". Drag to move; the spot is remembered. Starts in the bottom-right corner.
- **Dropdown = the lanes:** click the button to open it, click again to close. Each chat is a turf strip with its horse placed by state; hover brightens it and shows ↗ ✕; click opens it in place (checklist, last prompt, Open / Handoff / End). A permission request opens its lane by itself with Allow / Deny / Open in Terminal.
- **One window:** End prints the receipt and Handoff opens the handoff editor as a sheet inside the dropdown (the hub page `/?mac=1`, `&handoff=<lane id>`), with ‹ Lanes to go back. No separate full window.
- **Projects:** an opened lane shows "Last time in <project> · Next step" with Copy last handoff, or a "Which project?" menu. The menu bar has "Start Claude Code with the project's last handoff". `DERBY_FORCE=dropdown-open-<n>` opens lane n at launch.
- **Claude app:** menu bar › Follow the Claude app (asks for Accessibility once). `ClaudeAppReader.swift` reads the app's window once a second while it's on the current desktop and posts the chat's name and working / done (never its text). Claude Code sessions in the app are left to the hooks. On another desktop or minimized the lane says "Can't see this chat right now". `DERBY_FOLLOW=1` turns it on for a test run.
- **First run:** once, and only if the extension isn't already there (the hub has heard from it, or a Chromium profile's `Secure Preferences` lists an unpacked extension named Derby; only extension paths and manifest names are read). "See your web chats too" shows steps for the default browser only: Arc, Dia, Chrome, Edge or Brave, each with its own extensions address (Edge: Developer mode is in the left sidebar). Safari or Firefox: "Derby can't see chats in Safari yet" with Use Chrome or Arc instead. Show the folder copies the extension to `~/Library/Application Support/Derby/Derby Extension` and selects it in Finder. The status line turns to Connected when the hub hears from the extension, then the screen closes itself.
- **Menu bar (checkered flag):** Show Derby, Follow the Claude app, Connect Claude Code (runs the hook installer with `--write`), Start at login, Quit.
- Where the hub comes from: `DERBY_ROOT` if set, else the packed copy, else the `ai-companion` folder baked into `Info.plist` (`DerbyRoot`).
- **Test switches:** `DERBY_PORT=47899` (with the hub's `DERBY_STATE=/some/file.json`) runs against a second hub so the real session isn't touched; `DERBY_REDUCE_MOTION=1` shows the Reduce Motion look; `DERBY_FORCE=open | dropdown | dropdown-todos | dropdown-hover | firstrun | firstrun-<arc|dia|chrome|edge|brave|safari>`. A hub the app starts on a test port keeps its session and mac-token in `~/.derby/test-<port>/`. `DERBY_OUT=/some/dir bash build.sh` builds a test copy without touching a running Derby.
- The horse is generated from the design system: `python3 desktop/Derby/gen-horse.py` from `ai-companion/` after the horse changes.

| File | What |
| --- | --- |
| `Sources/Derby/main.swift` | App delegate, menu bar item |
| `Hub.swift` | Starts/stops the hub, follows `/api/events`, End / Open / seen |
| `Launcher.swift` | The button: drag, click, pill, pulse, placing the window and the first-run panel |
| `Dropdown.swift` | The lanes: turf strips, hover peek, open in place, Allow / Deny |
| `FirstRun.swift` | "See your web chats too": steps for loading the extension, live connection status |
| `WebSheet.swift` | The hub page as a sheet in the dropdown: receipts and handoffs |
| `ClaudeAppReader.swift` | Follows the Claude desktop app through Accessibility |
| `Horse.swift`, `HorseGeo.swift` | The horse and bulb, drawn natively |
| `Bell.swift` | The finish bell (design/sound/sound.md), synthesized at launch |
| `Model.swift` | Lane model, colours (dark tokens), fonts |
