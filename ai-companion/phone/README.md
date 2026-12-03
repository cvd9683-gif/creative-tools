# Derby for iPhone: first mockup

SwiftUI, view-only, **made-up data only** (the gig-poster session from PRD §4). No pairing or relay yet. Scope: `../SCOPE.md`, iPhone section.

Three screens:
1. **Tracks:** one lane per chat. The horse's spot shows the state: gate = idle, mid-track = working (it gallops), finish with the lit yellow bulb = your turn. The icon shows where the chat lives (Terminal, Mac app, browser).
2. **One track:** state, where it lives, and Claude's checklist.
3. **Receipt:** read-only, one bar, one sentence, one prompt to try.

Screenshots: `screenshots/`.

## Run it

Open `Derby.xcodeproj` in Xcode, pick an iPhone simulator, and press Run. To install on your phone, pick your free Apple account under Signing & Capabilities (reinstall every 7 days).

To open a screen directly (handy for screenshots), launch with `-screen track1` … `track4` or `-screen receipt`:

```
xcrun simctl launch booted edu.nyu.itp.derby -screen receipt
```

## Notes

- The horse drawing is copied from `desktop/Derby/Sources/Derby/Horse.swift` and `HorseGeo.swift`, so both apps match. Copy again if the Mac horse changes.
- The fonts are copies of `design/fonts/*.woff2`, registered at launch. iOS names the variable-font instances oddly (for example `AtkinsonHyperlegibleNext-Regular_Bold`); see `Theme.swift`.
