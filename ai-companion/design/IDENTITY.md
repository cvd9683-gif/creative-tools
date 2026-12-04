# Derby's look: the racing poster

Chosen by Cathy on Dec 4 from her references (mid-century racing posters, screen prints, a tarot-style card, a pattern of runners). Everything Derby shows follows this: the Mac app, the browser panel, full Derby, the website and the icon. Board: `design/identity-board.png`.

## The idea

A printed racing poster. Flat shapes in a few inks, no outlines, a little paper grain. Horses gallop low and long with a cast shadow on the turf. Jockeys wear silks with patterns, and each AI service has its own silk.

## Colours (`design/tokens.css`)

**Dec 4: the turf is deep grass green, not chartreuse** (Cathy chose B in `design/pill/greens.png`, to match the riders' lane preview). Sky and hills went paler with it.

| Token | Light | Night | Use |
| --- | --- | --- | --- |
| `--paper` | `#f3ebd8` | `#14170f` | ground: cream poster paper |
| `--paper-raised` | `#fbf6ea` | `#1e2217` | cards, placards |
| `--ink` | `#24201a` | `#f3ebd8` | text |
| `--sky` | `#e4ece3` | `#121a1c` | pale sky, feature bands |
| `--turf` / `--turf-stripe` | `#3d8738` / `#4a9645` | `#1f4a20` / `#265627` | deep grass green, mown stripes |
| `--turf-riser` | `#2c6f29` | `#10300f` | the step between lanes |
| `--hill` | `#b6d39c` | `#1f3b24` | far hills |
| `--awning` | `#e2412d` | | the red: awning, main buttons |
| `--bulb` | `#f5c400` | | **only** "your turn" and the finish bulb |
| horse coat / far side / mane | `#b05a2c` / `#73361a` / `#3b1e10` | | chestnut, two tones |

## Silks: colour **and** pattern per service

A pattern means services stay apart for people who can't tell the colours apart.

| Service | Silk | Pattern |
| --- | --- | --- |
| Claude, Claude Code | red `#e2412d` | white star |
| ChatGPT | cobalt `#3346b8` | white hoops |
| Grok | ink `#24201a` | white diamonds |
| Gemini | yellow `#f5c400` | dots |
| anything else | pink `#ef7fb0` | sash |

The pill's dots use the silk colours. Your turn adds a yellow ring and glow around the dot; the silk colour stays, so you can still tell which chat is waiting.

## Shapes

- **No outlines** on horses, lanes, placards or flags. Shapes are told apart by colour.
- **The horse:** Derby's one horse drawing (`GEO` in `design/components/derby.js`, `HorseGeo.swift` on the Mac). Flat chestnut body, darker far legs, dark tail and hooves, cream saddle cloth, white breeches, silk torso, arm and cap. Cast shadow: the body shape squashed to 16% height and skewed back, `rgba(40,58,8,.42)`.
- **Speed streaks** behind a working horse: short rounded lines, white at 55%.
- **Grain:** a still noise layer, multiply, 16% (`--grain` in `derby.css`). Never animated.
- **Corners:** 14–20 px on cards and sheets, pills fully round. Borders, where needed, are 1 px in `--rule`, never heavy ink.
- **Type:** Big Shoulders for titles and numbers (poster lettering), Atkinson Hyperlegible Next for everything else.

## Motion

One idea per motion, all off with Reduce Motion:
- the horse gallops while working and glides toward the finish
- a lane that turns your turn: the horse runs in, the bulb lights with one short pulse, the bell rings once
- lanes slide in when a chat starts and out at 4 am
- cards lift slightly on hover, buttons press down

## App icon

`design/icon/derby-icon-1024.png`, from `design/icon/icon.html`: the horse in Claude-red silks with the star, galloping on chartreuse turf under a sky toward the yellow bulb, with speed streaks and grain. Mac build: `sips` to the iconset sizes, `iconutil -c icns`, `CFBundleIconFile`.
