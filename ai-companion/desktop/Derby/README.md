# Derby for Mac

A small black horse button you can drag anywhere on screen. Click it to open the full Derby window beside it; click again to close it. Swift package (SwiftUI + AppKit), macOS 14+.

```bash
bash ai-companion/desktop/Derby/build.sh      # builds desktop/Derby/build/Derby.app
open ai-companion/desktop/Derby/build/Derby.app
```

- **Hub:** on launch Derby uses a hub already listening on 127.0.0.1:47800, or starts `hub/server.mjs` itself (log in `~/.derby/hub.log`) and stops it when you quit from the menu. `build.sh` packs Node (the one on your PATH when you build) and `hub/`, `api/`, `extension/`, `node_modules/` into `Contents/Resources`, so the app runs without the repo or a Node install. **Rebuild after hub or page changes** for the app's own hub to pick them up. Without a packed copy it falls back to Node from your login shell.
- **Button ("the rim is the track", option E, Dec 4):** a non-activating floating panel (never takes focus), a fixed 124 × 52 black pill. Derby's horse sits in the middle in Claude-red silks: it gallops while any chat is working and stands still otherwise. The pill's edge is the course: each chat (4 at most, then "+N"; your-turn and working chats are picked first) is a short streak in its silk colour running clockwise round a faint rim, finishing at the top right. Position is by time since the reply started, never progress, and never reaches the finish. Idle chats wait at the finish, dimmed. A chat Derby can't see right now sits there at 45%. Your turn: a short yellow streak glowing at the finish, several lined up backwards along the top. One pulse when the first chat becomes your turn. Reduce Motion: a still horse, a working streak halfway round. No chats: the pill dims to 50%. Drag to move; the spot is remembered. Starts in the bottom-right corner.
- **Quitting:** right-click or Control-click the button for Open Derby, Settings and Quit Derby. Clicking the pill (or Open Derby) gives the dropdown the keyboard, so ⌘Q quits Derby and Esc closes the dropdown. The dropdown is a non-activating panel, so the app you were in stays in front and gets the keyboard back when it closes. A permission prompt opening by itself never takes the keyboard. `DERBY_FORCE=click` clicks the pill once 3 s after launch (keyboard tests).
- **One copy:** a second Derby (for the same hub port) shows the first one's dropdown and quits. The lock is `derby-app.lock` in `~/.derby` (or `~/.derby/test-<port>`).
- **Dropdown = the lanes:** click the button to open it, click again to close. Each chat is a turf strip with its horse placed by state; hover brightens it and shows ↗ ✕; click opens it in place (checklist, last prompt, Open / Handoff / End). A permission request opens its lane by itself with Allow / Deny / Open in Terminal.
- **One window:** End prints the receipt and Handoff opens the handoff editor as a sheet inside the dropdown (the hub page `/?mac=1`, `&handoff=<lane id>`), with ‹ Lanes to go back. No separate full window.
- **Projects:** an opened lane shows "Last time in <project> · Next step" with Copy last handoff, or a "Which project?" menu. The menu bar has "Start Claude Code with the project's last handoff". `DERBY_FORCE=dropdown-open-<n>` opens lane n at launch.
- **Carnival look** (Cathy, Dec 4; `design/looks/looks.html?look=carn`): the dropdown, first-run and setup screens are cream paper with the red and white awning, 2 pt ink borders, red primary buttons with a hard ink shadow, and paper switches. The dropdown's lanes are one stepped lawn like the original (`design/components/derby.js`, Lawn): rows step down toward you, back rows are narrower, each horse overlaps the row behind, with a numbered placard in the chat's silk, a gate, a chalk finish, and a post with its bulb. Hover brightens a row and shows the full name and step, plus ↗ ✕. A click opens the row's card in place. The pill stays black.
- **First launch:** a one-line hint beside the pill, "This is Derby. Click it to see your chats", stays until you click the pill (`pillHintShown`; `DERBY_FORCE=hint` shows it). Then the first-run screen if it's needed, then Set up Derby. Set up Derby also shows on its own when the first-run screen was seen before but setup wasn't.
- **Set up Derby** (`Setup.swift`): shown once after the first-run screen, and any time from Settings › Set up Derby. Switches for Claude Code (runs the hook installer, `--write` or `--remove`), the Claude app and the Grok app (Accessibility is asked for only when one is switched on). No API key: handoffs are free without one (Cathy, Dec 4). Anyone who wants a key can still run `npm run set-key`. `DERBY_FORCE=setup` shows it. `setup-auto` also turns Claude Code on; run it with `HOME` pointed at a scratch folder.
- **Test builds:** `DERBY_OUT=<dir> DERBY_BUNDLE_ID=app.derby.mac.test bash build.sh`. Its own app id keeps a test copy out of your Derby's saved settings and Accessibility entry.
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
| `Launcher.swift` | The button (rim track and horse): drag, click, right-click menu, pulse, placing the dropdown and the first-run panel |
| `SingleCopy.swift` | Only one Derby at a time |
| `Dropdown.swift` | The lanes: turf strips, hover peek, open in place, Allow / Deny |
| `FirstRun.swift` | "See your web chats too": steps for loading the extension, live connection status |
| `WebSheet.swift` | The hub page as a sheet in the dropdown: receipts and handoffs |
| `ClaudeAppReader.swift` | Follows the Claude desktop app through Accessibility |
| `Horse.swift`, `HorseGeo.swift` | The horse and bulb, drawn natively |
| `Bell.swift` | The finish bell (design/sound/sound.md), synthesized at launch |
| `Model.swift` | Lane model, colours (dark tokens), fonts |
