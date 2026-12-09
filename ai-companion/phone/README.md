# Derby for iPhone

SwiftUI, view-only. Shows your Mac's chats as tracks, live from the Derby relay (`../relay/README.md`). Scope: `../SCOPE.md`, iPhone section.

Screens:
1. **Pair:** the relay's address and the 6-character code from the Mac. `POST /v1/pair` → `{room, phoneKey}`, kept in the Keychain (this device only).
2. **Tracks:** one lane per chat, live from `GET /v1/rooms/:room/board?since=&wait=25` (a long poll, only while the app is open). The rider's spot shows the state: gate = idle, along the track by time = working (never progress), finish with the lit bulb = your turn. The icon shows where the chat lives. A `401` means the phone was unpaired, so it goes back to Pair.
3. **One track:** state and where it lives. View-only: Open, Allow and End are on the Mac.

The relay sends names, service, state, place and reply start only, never chat text.

## Try it with the Mac (same Wi-Fi)

1. On the Mac: `npm run relay`, then `npm run phone -- connect http://127.0.0.1:8787`, then `npm run phone -- code`.
2. Open `Derby.xcodeproj` in Xcode and run on your iPhone (pick your free Apple account under Signing & Capabilities; reinstall every 7 days).
3. In Derby on the phone: relay address `http://<your Mac's Wi-Fi IP>:8787` (System Settings › Wi-Fi › Details on the Mac), and the code. iOS asks to find devices on your local network: allow it.

Plain `http` works only in the Debug build (`Info-Debug.plist`, `NSAllowsLocalNetworking`). A real relay must be `https`. Phone buzzes come from the free ntfy app (`npm run phone -- ntfy on`), with no code in this app.

**Simulator, no typing (Debug only):** `xcrun simctl launch booted edu.nyu.itp.derby -relay http://127.0.0.1:8787 -pairCode ABC123`.

**Made-up session for screenshots:** launch with `-demo 1` (under the Made-up data strip). `-screen track1` … `track4` or `-screen receipt` opens that screen of it.

Screenshots: `screenshots/`.

## Design files

`sync-design.sh` copies `design/tokens.json` (colours, read by `Theme.swift`, night theme) and the lane riders (`design/riders/`: 4 gallop frames and the standing pose per service) into `Derby/`. Run it again when those change. The riders move like the Mac's (gallop option D): 100 ms frames, a lift each stride, speed streaks, still with Reduce Motion.

## Notes

- The horse drawing is copied from `desktop/Derby/Sources/Derby/Horse.swift` and `HorseGeo.swift`, so both apps match. Copy again if the Mac horse changes.
- The fonts are copies of `design/fonts/*.woff2`, registered at launch. iOS names the variable-font instances oddly (for example `AtkinsonHyperlegibleNext-Regular_Bold`); see `Theme.swift`.
