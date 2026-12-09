# Derby testing log

## 1. Adapter spike on the live sites (PRD F2, step 1 of the build). Not done yet.

The page readers run on **guessed** selectors, one file per site in `extension/content/sites/` (`claude.js`, `chatgpt.js`, `grok.js`; Grok's are the weakest guesses). None has been checked against the real site: this cloud session can't log in. Do this in your own Chrome, logged in. Do 10 tries on Claude first, then at least 3 each on ChatGPT and Grok.

**Load the extension**
1. Chrome → `chrome://extensions` → turn on **Developer mode** → **Load unpacked** → pick `ai-companion/extension/`.
2. Click the Derby icon in the toolbar to open the side panel.

**Turn on logging** in a chat tab: DevTools console → `localStorage.derbyDebug = "1"` → reload. Each update logs the site and which selector matched (`userSel`, `replySel`, `workingSel`), the prompt count, and whether it thinks a reply is running.

**Run 10 tries** and fill in the table. A try counts as correct only if all three happen within 2 s: the row shows Working… while Claude writes, switches to Your turn when it finishes (with the chat in a *background* tab), and the count goes up by one.

| # | Site | Working detected | Your turn detected | Count right | Last prompt right | Step label seen | Notes |
| - | - | - | - | - | - | - | - |
| 1 | | | | | | | |
| 2 | | | | | | | |
| 3 | | | | | | | |
| 4 | | | | | | | |
| 5 | | | | | | | |
| 6 | | | | | | | |
| 7 | | | | | | | |
| 8 | | | | | | | |
| 9 | | | | | | | |
| 10 | | | | | | | |

**Pass:** 9 of 10. **If the selectors don't match:** inspect a user message, a reply and the stop button in DevTools, then update `SEL` in that site's file in `content/sites/`. Those are the only files that know each site's markup. Or send Claude a screenshot of the Elements panel and it'll update them.

**Also check here, because the cloud test couldn't:**
- Your turn only when the chat's tab is in the background. A reply finishing while you're looking at the tab goes straight to Idle. Headless Chrome reports every tab as focused, so this couldn't be tested automatically.
- The bell rings with the side panel **closed** (offscreen document). It's not yet known whether Chrome lets that play without a click first.
- Switching to a Your-turn tab clears it.

## 2. What's been tested automatically (Nov 24)

- `npm test`: 19 passing. They cover pasting, token estimates, the prompt-swap saving, receipts, session rules (end, undo, tab closed, end session, sent-this-session), handoff Markdown, and both API functions against a fake Claude server (request shape, refusal, bad input, CORS).
- Hosted demo in headless Chromium, clicked through: hover card, End, receipt, consent sheet, prompt swap, handoff.
- Paste-in in headless Chromium: paste → row → receipt → handoff. Without the API, the error state shows correctly.
- Extension loaded unpacked in Chromium, on **fake** claude.ai, chatgpt.com and grok.com pages built to match the guessed selectors (Nov 25: three tabs → three rows with the right service, ChatGPT and Grok replies detected as working):
  - rows appear per tab
  - "sent this session" counts
  - closing a tab sinks the row and leaves "Receipt ready"
  - onboarding opens on install

  This proves the pipeline (content script → service worker → storage → panel), not the selectors.
- **Not tested at all:** the live claude.ai markup, the real Claude API (no key in that session), and Vercel deployment.

## 2b. Hub and Claude Code (Nov 25)

- `npm test` adds 5 hub tests (24 total): Claude Code prompt → working with a step → your turn → session end; permission prompt → your turn → working again; browser chats forwarded; other origins refused; the hook stays silent with no hub.
- **Real Claude Code run** (CLI 2.1.332, `claude -p` with Derby's hooks): the hub got the prompt, the step "Running a command", the reply, and the session end (row ended, receipt waiting).
- Extension + hub in Chromium with fake site pages: three browser chats and two Claude Code sessions on one lawn, both on the hub page and in the side panel.
- **Still to check on your Mac:** an interactive Claude Code session (not `-p`), and how it feels with the hub page as a small window next to your work.

## 2c. Derby for Mac, Step 0: can the apps be read? (Nov 25, Cathy's Mac, macOS 26.6)

Sensors decided with Cathy: Claude Code → hooks; browser chats (ChatGPT in Arc etc.) → the extension; Accessibility only for desktop apps (Claude app, ChatGPT app). Derby must work whatever desktop or full-screen Space each app is on.

**Probe** (`desktop/ax-probe.swift`). The first version's verdicts were false positives (Arc's "messages" were recent-history menu items; Claude's page was still empty). Fixed: only text inside web content counts, waits up to 8 s for Chromium to build its tree, exact app names (prefix matching caught helpers and an unrelated "Grok Bot" app). Results:

| App | Verdict |
| - | - |
| Claude app (`com.anthropic.claudefordesktop`) | **Readable** while on the current desktop: 598 text elements, 197 message-sized. Stop button is labelled **"Stop response"**, appears while writing and goes away when done (seen ~10 times, 11:44–12:01) |
| Arc, Safari | Window was on another desktop, so nothing seen. Not pursued: browsers go through the extension |
| ChatGPT app, Chrome, Grok app | Not running / not installed |

**(a) Observer across desktops** (`desktop/ax-watch.swift`: grab the Claude window on the current desktop, AXObserver on the app, check once a second through the grabbed handle).
- The grabbed handle **stays alive** off-desktop (role reads fine; the app's window list drops it, as expected).
- But the content **freezes**. Run 2: a reply was writing (Stop showing) when Cathy left Claude's desktop at 12:01:27. For the next 15 min there was not a single value change, the element count stayed at 428 and Stop stayed "visible". On return at 12:16:27 the tree updated within 1 s to done (Stop gone). On-desktop, a writing reply gives 6–20 value changes a second, so this is a frozen tree, not a quiet reply. Most likely Chromium stops updating the page of a window it considers hidden.
- Verdict: **no.** Reading a Claude-app chat on another desktop gives stale state, and stale "working" looks exactly like real "working".
- Not yet tested: a window on the current desktop but fully covered by other windows, or minimized. Chromium may freeze those too.
- The desktop-switch log line never fired (NSWorkspace notification, even with NSApplication); "listed no" was used as the off-desktop signal instead.

**(b) alt-tab-macos.** Not needed for this question: the problem isn't finding the window on another desktop (the handle we already hold works), it's that the app stops updating what it exposes. Listing windows on other Spaces wouldn't make the content fresh.

**(c) Fallback, to build:** when the Claude window isn't on the current desktop (or is minimized), the row shows "Can't see this chat right now. It's on another desktop." and no working/done state. It updates within ~1 s of coming back.

**ChatGPT in Arc, background tab** (12:00–12:16). The extension connected to the hub at 11:59:59 (Arc Profile 15) but read **every ChatGPT chat as "unreadable"**: `found: users 0, replies 0`. The guessed selectors in `content/sites/chatgpt.js` don't match the live page, so the background-tab delay couldn't be measured yet. Next: get the real markup, fix `SEL`, repeat.

**ChatGPT markup, Dec 3** (console snippet in Arc, one chat, while a reply was being written). The old layout (`data-message-author-role`) is gone. Now in `content/sites/chatgpt.js`:
- your messages: `[data-user-message-bubble="true"]` (2 on the page)
- replies: `[data-chatgpt-assistant-response]`, text in `[data-markdown-text-style="assistant-message"]`
- working: `button[aria-label="Stop"]`, and the turn has `data-talvt-turn-state="in_progress"`
- the page draws only some turns (`data-virtualized-turn`), so a long chat may count fewer messages than were sent. Not checked yet.
- Still to check: the same chat at rest (Stop gone, row becomes Your turn), then the background-tab delay.

## 2d. Derby for Mac, Step 1: the island shell (Nov 30, Cathy's MacBook Pro with notch, macOS 26.6.2)

- `bash desktop/Derby/build.sh` builds Derby.app (Swift 6.4, ad-hoc signed).
- Island sits around the notch: horses left in silk colours (Claude Code's galloping), "1 running" right. Hover expands it to the mini lawn: one track per chat, Open / End pills, "can't read this chat" for unreadable rows, "N more on the full lawn" past five rows. Checked by screenshot.
- Fonts: CoreText loads the design system's .woff2 files directly (Big Shoulders wordmark, Atkinson Hyperlegible labels).
- Hub: with a hub already running, Derby used it. With none, Derby started its own (nvm Node), quitting Derby stopped it, relaunching started it again. First try failed: `/opt/homebrew/bin/node` exists on this Mac but is broken (missing ICU library), so Derby now asks the login shell first and checks each candidate runs.
- **Not yet checked:** the bell and the your-turn pulse on a real finish, Reduce Motion, Start at login, Connect Claude Code from the menu, Open for each surface, a Mac without a notch, full-screen apps.

## 2e. Island look + which chats get a row (Nov 30)

- **Row rule** (Cathy): a chat gets a row only once you send a message in it this session (`joined`); unread/unused tabs stay off. Chats Derby can't read are never rows and never "running": one line under the lawn, "Can't read N chats right now, so Derby isn't guessing." A never-used chat that closes prints no receipt. Applies to the hub page, side panel, toolbar badge, bell and the island. `npm test`: 28 passing (4 new).
- **Expanded island** is now the real lawn: the hub page in a WKWebView (`/?island=1`: dark, transparent, no footer or status line, the Mac app rings the bell). Retries until the hub is up; reloads when the hub restarts.
- **Compact island**: the design-system horse (generated from `design/components/derby.js`), 34×23 pt, silk colours, lit bulb in front of a horse whose chat is your turn, "Your turn" in bulb yellow.
- Screenshots (window-only capture, `DERBY_FORCE=compact|expanded`): compact 2 running, compact your turn (+ the pulse frame), expanded running, expanded your turn. Your turn was produced with made-up Claude Code hook events (session "derby-screenshot"); that test chat was then removed from `~/.derby/session.json` (backup kept next to it).
- Cleared 7 empty receipts left over from Nov 25 (tabs that closed before the row rule; 0 messages each).
- **Not yet checked:** clicking and hovering inside the expanded lawn (the panel never becomes key; WebKit may not send hover there), the bell's sound, Reduce Motion.

## 2f. Island → horse button; receipts wait for End session (Dec 2)

- Cathy moved away from the Dynamic Island (too little room): Derby for Mac is now a draggable black horse button; hovering opens the full Derby window (hub page `/?mac=1`, nothing clipped), clicking pins it.
- Checked by window-only capture: the full window opens above/below the button and stays on screen (bottom-right and top-right positions). Button: galloping while working; your turn = still horse at a lit bulb.
- Hover test (pointer moved onto the button by a script): opened within 1 s; closed after the pointer left in one run. In an earlier run it stayed open; most likely the window had focus (Cathy may have clicked into it), which keeps it open by design. Not fully explained.
- Receipts: a chat that ends on its own (tab closed, Claude Code quit) prints nothing and shows no slip; its receipt prints with the others at End session. Moved 3 auto-printed/waiting receipts in Cathy's session to that list (backup `~/.derby/session.backup-2026-12-02.json`). `npm test`: 30 passing.
- Page-structure report for unreadable chats is in the extension (needs the extension and a ChatGPT tab reloaded in Arc).
- **Not yet checked:** typing in the window (consent sheet), hover effects inside the page, the pulse ring on screen, dragging by hand, Reduce Motion.

## 2g. Horse button: running and your turn shown separately (Dec 3, handoff 6.2b)

- **Horse = the AI.** It gallops while any chat works, even when another waits on you, and wears that working chat's silks. Still when nothing works, dimmed with no rows.
- **Bulb = you.** While any chat is your turn the button becomes a pill: horse, lit bulb, number waiting (Big Shoulders). Back to a circle when nobody's waiting. The pulse ring follows the pill shape.
- The pill grows toward the middle of the screen. First try grew to the right and hung 34 pt off screen at the right edge: the SwiftUI host was resizing the panel itself. Fixed (`sizingOptions = []`); now x 1660 → 1626 as a pill, back to 1660 as a circle.
- **Reduce Motion:** still horse plus three short silk ticks under it, so "running" still reads. Checked with `DERBY_REDUCE_MOTION=1` (new test switch; the Mac's own setting wasn't touched).
- VoiceOver label now reads both: "Derby: 2 running, 1 your turn".
- How it was checked: a second hub on `DERBY_PORT=47899` with `DERBY_STATE` in a scratch folder, fed made-up Claude Code hook events; the app now reads `DERBY_PORT` too. Window-only captures: 2 running + 1 your turn, 3 running (circle), 3 your turn (still horse, "3"), Reduce Motion. Cathy's real session wasn't touched.
- **Not yet checked:** the pulse and bell on screen at the moment the pill appears, a button dragged to the left half (should grow right), dragging while it's a pill.

## 2h. Click, Node packed in the app, first-run screen (Dec 3, handoff 6.2c)

- **Click, not hover:** the hover timer is gone. Clicking the button opens the window, clicking again closes it. **Not checked by hand yet** (it needs a real click; no pointer was moved by script).
- **Node packed:** `build.sh` copies Node v24.14.0 (nvm), `hub/`, `api/`, `extension/`, `node_modules/` and `package.json` into `Contents/Resources` (app is 146 MB). Checked with a copy of Derby.app outside the repo, launched with `PATH=/usr/bin:/bin` (no nvm, no Homebrew): it started its own hub with the packed Node and packed `server.mjs`; `/?mac=1`, `hub.js`, `tokens.css` and `session.js` served 200; the packed `api/_lib.js` and `handoff.js` import the Claude SDK with the bare PATH. No Claude API call was made.
- **Still needs Node on the PATH:** the Claude Code hook. `hub/install-claude-code-hooks.mjs` writes `node "…/claude-code-hook.mjs"`; on a Mac without Node the hook won't run. Fix belongs in `hub/` (use `process.execPath`), passed to the cloud session.
- **First run:** once, "Want web chats too?" beside the button with Add the browser extension / Not now. Add leads to three steps and Show the folder. Both screens checked by window capture; the panel re-fits when it switches. Cathy clicked through it during the test: Show the folder copied the extension to `~/Library/Application Support/Derby/Derby Extension` and opened Finder there.
- Quitting with a signal (not the menu) leaves the app's own hub running. Menu Quit stops it (Nov 30). Unchanged.
- **Not yet checked:** a real click on the button, the first-run panel on a Mac that has never run Derby (Cathy's copy will show it once on next launch).

## 2i. Dropdown, Agent Huddle style (Dec 3, handoff 6.3, Mac side)

- Click the horse button → a black dropdown beside it. One row per chat:
  - horse in its silks (gallops while working), with a bulb badge on your turn or needs permission
  - name, with " · Terminal" dropped because the icon says it
  - where-it-lives icon and status: current step from the hooks, "Your turn", "Needs permission", or "Waiting for your next prompt"
  - ↗ jump-to and ✕ End
- Footer: the "Can't read N chats" line when there are any, and Open full Derby.
- ✕ ends the chat and opens the full window, where its receipt prints.
- Clicking a row opens Claude's to-do list (filled check = done, hollow = not yet, current item bold); the panel re-fits. A permission row gets a yellow border with the command and Allow / Deny / Open in Terminal.
- Checked by window capture against a test hub (`DERBY_PORT=47899`): a working row ("Editing files", 4 to-dos open), a your-turn row, a needs-permission row. `todos` and `permission` were written into the test session file by hand; **the hub doesn't produce them yet** (spec in the handoff, 6.3 status).
- Opening the dropdown puts away the first-run note (same spot). The note shows again on the next launch until Not now or Done.
- **Not yet checked:** real clicks (row, ↗, ✕, Allow / Deny), End → receipt on screen, Reduce Motion in the dropdown, more than six rows (it scrolls past 420 pt).

## 2j. The dropdown is the lanes (Dec 3, handoff 6.3c) + hub side of Allow / Deny (6.3b)

- **Lanes:** each chat is a turf strip (dark-theme `--turf`, `--turf-lip`, `--turf-riser`, stripes) with a finish line and bulb. The horse is placed by state:
  - at the gate when idle
  - creeping right while working (from `replyStartedAt`, 82% × (1 − e^(−s/50)), never reaching the finish on its own)
  - at the lit bulb on your turn or needs permission
- **Above the strip:** name and where-it-lives icon with the step. A lane needing permission gets a yellow border.
- **Hover:** the lane brightens (white lip), the step shows in full, ↗ ✕ fade in. The horse button's hover label reads "2 running · 1 your turn" (a tooltip).
- **Click:** opens the lane in place, one at a time. Inside: Allow / Deny / Open in Terminal on top when asking, then the checklist, "You asked" with the last prompt, and Open / Handoff / End. Open is yellow only on your turn without a pending permission (one primary per view).
- **A new permission request opens the dropdown and that lane by itself.** Once it's answered (in Derby or Terminal) the lane closes again, unless another lane was opened since.
- **Handoff** opens the full window at `/?mac=1&handoff=<lane id>`. **The page doesn't act on `handoff=` yet** (`hub/page/hub.js`, cloud session).
- **Checked against a test hub (port 47899) with real hook payloads:**
  - TodoWrite `tool_input.todos` became `lane.todos` (3 items).
  - A real `POST /api/claude-code-permission` showed as `lane.permission` and opened the lane by itself (capture).
  - `POST /api/permission` was refused without the token and refused with a page `Origin` ("only the Derby Mac app can answer permissions"). With the Mac token it returned ok, the waiting request got `{"decision":"allow"}`, and the lane closed (dropdown 542 → 375 pt).
  - Captures: lanes with one asking, hover peek on a working lane.
- **To-do payload, from Cathy's own transcripts (keys only, no content):**
  - **No TodoWrite call in any of her 32 Claude Code transcripts**, and this Terminal Claude Code (2.1.335) session has no TodoWrite tool.
  - The plan tool that does appear is `mcp__ccd_turn__update_plan` (271 calls, design-week and thesis sessions, newest Nov 25). It comes in three forms: `{items: [{content, status}], scope}` (167), `{start, done: [int]}` (52) and `{advance: bool}` (51). Status values: `pending`, `in_progress`, `completed`.
  - So `lane.todos` probably stays empty for Terminal Claude Code. The hub could map `update_plan`, keeping the list between the shortcut calls (cloud session). The live session below should confirm which tool names arrive.
- **Live Terminal tests: not run yet.** Two steps were Cathy's to do (blocked for Claude, rightly):
  1. Restarting her running Derby and hub on the new build. Her hub still runs the code from before `fcd3bf1`.
  2. `install-claude-code-hooks.mjs --write`. It adds a hook that answers permission prompts, so Cathy installs it herself.
  Still to do with her: Allow, Deny, Open in Terminal, no answer for 2 minutes (expect the Terminal prompt after the hook gives up at about 110 s; the docs don't say), and answering in Terminal while Derby still shows it.

## 2k. Claude app reader (SCOPE Must 5) and one Derby window (Dec 3)

**Claude app reader** (`desktop/Derby/Sources/Derby/ClaudeAppReader.swift`, menu bar: Follow the Claude app):
- **How it reads:** Accessibility, once a second, only while the app's window is on the current desktop and not minimized. It posts `POST /api/chat` with `surface: "app"`: the chat's name (page title without " - Claude"), working (a "Stop response" button shows) or done, and a count of your messages. Never chat text.
- **Chat identity:** the page's address (`AXURL` of the web area). Only chats (`/chat/<id>`) are followed. Claude Code sessions inside the app (`/epitaxy/session_<id>`) are left to the Claude Code hooks. When Derby read one on Dec 3, its message count jumped 4 → 14 in 15 s with no new message and "Stop response" never showed, so its bubbles and buttons don't mean what they mean in a chat.
- **Done** is called only after "Stop response" has been gone for 2 s, so a blink while a reply renders doesn't count as a new message.
- **Your messages:** bubbles with class `bg-[var(--cds-bg-user-message)]` are counted, never read (4 on the page Dec 3). What's on the page at first sight is the baseline, so only a new message puts the chat on the lawn. A reply starting also counts as a sent message.
- **Out of sight** (window on another desktop or minimized, or another chat was mid-reply when you switched): nothing is sent, so no stale state reaches the hub. The lane says "Can't see this chat right now", the horse stands dimmed at the gate, and the lane doesn't count as running or your turn. Open, it adds: bring the window here, or open the chat in the browser so Derby can follow it. Only the Mac app knows this; the hub has no field for it yet.
- **Checked Dec 3**, run from Terminal (which has Accessibility) against a test hub on 47899, with a Claude Code session open in the Claude app. The window, page address and title read fine. The count problem above is why Code sessions are now skipped. Moving the window to another desktop gave 0 windows and "can't see 1 chat" within a second. Bringing it back cleared that.
- **Not yet checked on a real chat (`/chat/…`):** the "Stop response" label and the bubble class. Both come from §2c and the Code session page.
- **Still to check with Cathy:**
  1. Send a message in the app: the lane should join and work, then turn to Your turn. This also shows whether Code sessions in the app use the same "Stop response" label.
  2. Move the window to another desktop: "Can't see", then back within about 1 s.
- **Derby.app needs Accessibility permission** (System Settings › Privacy & Security › Accessibility). Follow the Claude app asks for it. **Derby is signed ad hoc, so macOS may ask again after every rebuild.** A stable signature would fix that.
- **Hub side (cloud session):** `/api/chat` marks the browser extension as heard from on every post. App posts must not, or the status line and first-run check think the extension is connected. Also a field for "can't see right now", so the web page and the phone can say it too.

**One Derby window:** the separate full window is gone (no "Open full Derby"; the menu item is now Show Derby).
- **End** prints the receipt, and **Handoff** opens `/?mac=1&handoff=<lane id>`, both as a sheet inside the dropdown window (WKWebView, 460 pt wide, height from the page), with ‹ Lanes to go back.
- **A permission request** replaces an open sheet with the lanes.
- Checked by window capture on a test hub (47898): End on a chat with one exchange showed its receipt in the sheet.
- **The page shows its whole booth (wordmark, a small lawn) above the receipt.** A receipt-only page mode is needed (cloud session).

**Projects in the lanes (handoff 6.5a):** in an opened lane:
- When `lane.project.last` exists, it shows **"Last time in <project>** · Next step: …" and Copy last handoff, which copies the handoff's markdown.
- For a lane with no project, it shows one underlined "Which project?" menu: the hub's projects plus "New project…" (a small name box), which call `assign`.
- Menu bar: "Start Claude Code with the project's last handoff" (a checkmark, from `settings.handoffIntoClaudeCode`).
- **Checked Dec 3** on a test hub (47898) by window capture: a Claude Code lane in `portfolio-v2` with a saved handoff showed the line and button, and a ChatGPT lane showed "Which project?". `assign` with a new name moved the ChatGPT lane into a new project.
- **Not checked:** clicking the menu items and the New project box (window capture can't click), and the menu bar switch.

## 2l. One pill, fixed size (Cathy, Dec 3)

The horse button no longer grows. It's always one pill (86 × 52 pt, panel 102 × 68) with two fixed slots:
- **Left:** the horse gallops while any chat is working and stands when none is.
- **Right:** the bulb is dark when nobody's waiting, and lit yellow with the count when chats are your turn. The count's width is kept even when it's hidden, and more than 9 shows as 9+.
- **No chats:** the whole pill dims to half.
- **Pulse:** one pulse when the bulb goes from dark to lit, not again for later chats while it stays lit. The bell still rings for each chat that finishes.
- **Checked Dec 3** by window capture on a test hub (47898): no chats, working, your turn, and both. All four windows were 102 × 68, and nothing moved between them.

## 2m. Tiny race button, quitting, one copy (Cathy, Dec 3)

**Tiny race** replaces the horse and bulb pill (§2l). It's still a fixed 86 × 52 pill, with one thin track per chat:
- **Dots:** each chat is a dot in its silk colour. It sits at the left while idle, glides while working (same time curve as the lanes, up to 82% of the way), and sits at the right end glowing yellow for your turn or a permission prompt.
- **More than 4 chats:** your-turn chats are shown first, then working ones, kept in lane order, and the rest becomes "+N".
- **Checked Dec 3** by window capture on a test hub (47898):
  - No chats: dimmed, one faint track.
  - 4 chats (Terminal working, Terminal your turn, ChatGPT working, Grok idle), then again 20 s later: the working dots had moved about a third of the way.
  - 5 chats: the idle Grok chat dropped out and "+1" showed.
  - With `DERBY_REDUCE_MOTION=1`: the working dots sat in the middle.
  - The window was 102 × 68 every time.

**Quitting:**
- Right-click or Control-click the button opens a menu: Open Derby, Settings (Connect Claude Code, Follow the Claude app, Start Claude Code with the project's last handoff, Start at login), and Quit Derby.
- ⌘Q quits Derby only while a Derby window has the keyboard. Cathy found it never did: clicking the pill didn't give Derby the keyboard. **Fixed:** a pill click or Open Derby makes the dropdown key, a click inside it does too, and Esc closes it. A permission prompt opening by itself doesn't.
- **Checked Dec 3** on a test copy (47898). Keys were sent only to Derby's process (`CGEvent.postToPid`), so nothing could reach Terminal. The pill click was simulated with `DERBY_FORCE=click`, which runs the same code.
  - No click, then ⌘Q: Derby keeps running (no key window).
  - Click, then ⌘Q: Derby quits.
  - Click, then Esc: the dropdown closes and Derby keeps running. A ⌘Q after that doesn't quit it (keyboard released).
  - A permission request opened its lane by itself: the front app stayed the same (the Claude app), and ⌘Q to Derby didn't quit it.
  - Terminal kept running throughout.
- **Still for Cathy:**
  - Click the real pill and press ⌘Q.
  - Type in Terminal while a permission prompt opens.
  - Check that typing goes back to Terminal after Esc.
  - Try the right-click menu.

**One copy:** a lock file per hub port. Checked Dec 3 with two test copies on 47898: the second one quit right away, and the first one opened its dropdown.

## 2n. Set up Derby, for a new user without Terminal (Cathy, Dec 4)

The setup screen shows once after the first run. It has switches for Claude Code, the Claude app and the Grok app. **Dec 4, later: the API key field was removed.** Handoffs are free with no key (commit f54a7df), so the app doesn't ask for a key anywhere. The key checks below are history.
- **Checked Dec 4** on a test copy (47898) with `HOME` and `DERBY_KEY_FILE` in a scratch folder:
  - The screen renders.
  - `setup-auto` turned on Claude Code: the installer wrote all 9 hook events into the scratch `.claude/settings.json`, and the switch shows "Added. Start a new Claude Code session and it shows up."
  - It saved a made-up key to the scratch `.derby/anthropic-key`, with the file at `-rw-------` and the folder at `drwx------`. The screen then shows "Key saved" with Remove.
  - The real `~/.claude/settings.json` was not changed.
- **Found while testing:**
  - Test copies used the same app id as the real Derby, so they shared its saved settings. Clicks on a test window set `followGrokApp` and `setupShown` in Cathy's real settings.
  - Test builds now get their own id (`DERBY_BUNDLE_ID`).
- **Not checked:**
  - Real clicks on the switches.
  - The Accessibility prompt from a switch.
  - Typing or ⌘V into the key field. ⌘V needs the Edit menu, which Derby now has.
- **Hub side (cloud session):** `api/_lib.js` keeps its Claude client after the first call. A key saved after a failed call is only used after a hub restart. The Mac app restarts the hub when it started it. Re-reading the key file when there's no key yet would cover hubs started another way.

## 2o. Carnival look (Cathy, Dec 4)

- **Dropdown:**
  - Awning, a hill with the white rail, then one stepped lawn row per chat (back rows 64% as wide, as in `lawnGeometry`). Horses overlap the row behind.
  - The placards are numbered in silk colours and turn yellow for your turn. The bulb is lit at the finish post.
  - The opened card is cream paper (yellow tint for your turn) with an ink border and hard shadow, a "YOUR TURN" tag, and one red primary.
- **First run and setup:** same paper and awning. Setup has paper switches (turf when on) and a key field with a visible placeholder. The first run has one primary (Copy the address); Show the folder is outlined.
- **Checked Dec 4** by window capture on a test hub (47898), with 4 chats (working, your turn, working ChatGPT, idle Grok), closed and with row 2 open. Setup and first run (Chrome) were also captured.
- **Not checked:** hover (window capture can't hover), permission and away rows in the new look, and the receipt sheet's back button on paper.

## 2p. Zip for a second macOS account (Dec 4)

`bash desktop/Derby/build.sh`, then `ditto -c -k --keepParent build/Derby.app build/Derby.zip` (45 MB, not in git).
- **The packed Node needs only system libraries** (`otool -L`), so it runs on any Apple-silicon Mac.
- **Checked Dec 4:** the zip unpacks and its signature verifies. With a blank `HOME`, the hub inside it started and served `/api/state` and `/?mac=1` (port 47897).
- **Only one Derby per Mac at a time:** a Derby in Cathy's own account keeps port 47800. The test account's Derby would find that hub and show Cathy's chats. Quit Derby in her account before testing.

## 2q. Onboarding never showed (Cathy, Dec 4)

**Bug:** Cathy opened the new build and saw no onboarding. `extensionIntroShown` was already true from earlier tests, and Set up Derby was only shown after the first-run screen.

**Fixed:**
- At launch, if the first-run screen won't show but setup hasn't been seen, Set up Derby shows on its own.
- The first time Derby opens, a hint beside the pill says "This is Derby. Click it to see your chats" and stays until the pill is clicked.

**Checked Dec 4** on a test copy with its own app id and only `extensionIntroShown` set:
- Set up Derby opened above the pill and the hint opened to its left, level with it, both without any click.
- A simulated pill click (`DERBY_FORCE=click`) hid the hint and saved `pillHintShown`.
- The next launch showed no hint.

## 2r. Desktop apps on another desktop: launch flags (Cathy, Dec 4: must, top priority)

Cathy: "This tool would be dumb if everything had to exist on one desktop." The test: relaunch the app with `--disable-backgrounding-occluded-windows --disable-renderer-backgrounding --disable-background-timer-throttling`, then check whether its accessibility tree keeps changing off-desktop. In run 2 (§2c, no flags) it froze for 15 min.

**Grok Bot** (`com.anysphere.sand`) is Electron: it has `Electron Framework.framework`, so the same Chromium flags apply.

**Claude app, run 3, Dec 4, with the flags** (`ax-watch.swift 900 Claude`):
- **Setup:** relaunched with `open -a Claude --args …`. The main process got all three flags, and the renderers show `--disable-background-timer-throttling`. The other two act in the main process.
- **Caveat:** the window showed a **Claude Code session** (`/epitaxy/session_…`), not a chat. Derby doesn't read those (§2k), and they behave differently (see below).
- **On this desktop:** that page fires a steady ValueChanged ×10–20 and TitleChanged ×5–10 every second, even with no reply running (probably a status animation). A reply added "Stop" buttons and LiveRegion events.
- **Off-desktop for 82 s mid-reply (20:09:51 → 20:11:13):** not frozen like run 2.
  - TitleChanged and LiveRegion events kept arriving (48 in all), and the node count moved (758 → 774 → 716).
  - But **ValueChanged went to zero**, and **Stop stayed visible the whole time**.
  - Back on the desktop, Stop went away within 5 s.
  - So it's unclear whether the reply ended while away (and the tree didn't show it), or after return.
- **Verdict so far: partly.** The flags keep some updates flowing where run 2 had none, but this run can't show that "done" is seen off-desktop.
- **Next run:** a regular chat with a short reply (about 20 s). Leave the desktop as soon as it starts, stay away 2 min, and watch whether Stop goes away while still off-desktop.
- **Claude app, run 4 (a regular chat):** not caught yet. During a reply, the window left the desktop for only about 1 s.
- **Claude app, run 5, with flags** (`ax-watch.swift 1200 Claude`, 21:18 → 21:38, Dec 4): **the done signal reached Derby off-desktop twice.**
  - Off-desktop from 21:21:08 with Stop showing, Stop was gone at **21:23:44** while still off-desktop (LiveRegion and Title events with it).
  - Again: off at 21:33:45 with Stop showing, gone at **21:34:02**, still off-desktop.
  - In run 2 (no flags) nothing changed for 15 min.
  - **Verdict for the Claude app: the flags work for "done"**, though ValueChanged stays quiet off-desktop, so the reply text itself may not update.
  - Not recorded: whether those were chats or Code sessions.
  - **Grok Bot (run 2 above):** still nearly frozen with the flags.

**Grok Bot, Dec 4, without flags** (`ax-watch.swift 900 "Grok Bot"`, grabbed 20:39:16):
- **On this desktop** (67 s): 884 notifications, with activity in 43 of those seconds. The node count grew 356 → 436.
- **On another desktop** (79 samples over about 12 min, 20:41:57 → 20:54:16): **zero notifications**, and the node count stayed at 400. **Frozen, like the Claude app in run 2.**
- No button with "stop" in its label showed on this desktop. Either no reply ran while it was here, or Grok labels it differently (to find with `grokwatch.swift`).
- **With flags, run 1** (grabbed 20:55:06, 20 min): on this desktop, 1,756 notifications. Off-desktop only 6 samples, all quiet and with no reply running, so **not settled yet**.
- **What Grok Bot exposes** (`grokwatch.swift`, labels under 40 characters only, Dec 4). Bot names are left out here.
  - It's a multi-bot app. The page is a local file (`…/app.asar/dist/renderer/index.html`), so there is no chat URL.
  - The sidebar has one button per bot, and **its label carries the state**: `<bot>, Working` while it replies, `<bot>, Unread activity` when there's something new, both at once, or just `<bot>` at rest.
  - There's **no Stop button**. The composer shows "Send message".
  - **So the Grok reader reads the sidebar,** not the open chat. It follows every bot at once: Working → working, Working gone → done (your turn), Unread activity → your turn until you open it. The key is `grok-app:<bot name>`. That replaces the placeholder profile (`stopLabels`, `isChat`).
- **Sidebar reader built** (`AppReader`, Grok profile `sidebar: true`, bundle `com.anysphere.sand`, checked with `osascript -e 'id of app "Grok Bot"'`):
  - Reads only sidebar button labels and posts `grok-app:<bot>` (service grok, surface app, title = the bot's name).
  - A bot gets a row only after its first Working. Working → working. Working gone → done, sent with `tabFocused` = no Unread activity: your turn if there's something new, otherwise idle, since you're looking at it. Unread activity gone → idle.
  - **Checked Dec 4, 21:25,** on a test hub (47898), run from Terminal (which has Accessibility), with Grok Bot on this desktop. A bot that started working on its own got one row, working and joined (sent 1, base 0). No idle bots were added. It was still working 4 min later.
  - **Not checked yet:** working → your turn with one bell, and opening the bot clearing your turn.
- **With flags, run 2** (grabbed 21:15:46, 20 min, Grok Bot running with all three flags):
  - **On this desktop:** 1,955 notifications in 184 samples.
  - **Off-desktop** (five stretches, from about 30 s to 3 min): **2 notifications in 57 samples**, both TitleChanged, and the node count didn't move (344, then 364).
  - **Nearly as frozen as without flags (0).** Caveat: no bot's state is known to have changed while it was away, so "a label changed off-desktop" hasn't been tested directly. So far the flags don't look like enough for Grok Bot.
- **Earlier note:** relaunched at 20:55 with the three flags. They reached the main process, and a renderer shows `--disable-background-timer-throttling`. The same watch is waiting for its window.

## 2s. Pill option E, "the rim is the track" (Cathy chose it Dec 4)

Mockup: `design/pill/pill-options.html`, row E. Built in `Launcher.swift` (`LauncherButton` + `RimRace`), replacing the dots-on-lines race.
- **The pill:**
  - 124 × 52, with the same border and shadow as before.
  - The horse (`HorseView`, 37 × 25, Claude-red E2412D silks, no cast shadow) sits in the centre. It gallops while any chat works and stays still otherwise, and always still with Reduce Motion.
- **The track:**
  - The rim is the mockup's path, M26 3 H98 A23 23 0 0 1 98 49 H26 A23 23 0 0 1 26 3 Z, in white at 14%, 1.2 px.
  - Streaks are 2.4 px with round caps, 14 px long, and run clockwise. The finish is at distance 72, where the top straight ends.
  - Each streak's position is 0.82 · (1 − e^(−s/50)) of a lap past the finish.
  - Idle streaks wait at the finish at 35%. A chat Derby can't see right now waits there at 45% and doesn't move.
  - Your turn: a 10 px, 3 px wide streak in bulb F5C400 with a soft glow. Several line up backwards along the top straight, 13 px apart. PulseRing is unchanged.
  - Up to 4 chats, then +N. No chats: the pill is at 50%.
- **Silks on black** (`Palette.silk`, used only by the pill) now match the mockup: Claude E2412D, ChatGPT 3346B8, Grok F3EEE2, Gemini F5C400.
- **Screenshots (Dec 4):** `design/pill/pill-e-built.png` puts the mockup row on top and the built pill below, at the same 2× scale.
  - The three states (1 working, 2 working + 1 your turn, nothing running) come from a test copy on test hub 47898 with made-up chats, which was removed afterwards.
  - Matches the mockup.
  - **Caveat:** the "1 working" frame comes from the first pass, before the silks changed, so its streak is the older salmon. The other two use the final colours.
- **Not checked:** Reduce Motion, +N past 4 chats, and a can't-see chat, all on screen.

## 2u. Grok bots missing on the pill E build (Cathy, Dec 4)

- **Cause:** Accessibility. `TCC.db` held Derby's grant from 21:37, whose code requirement was the cdhash of that build (`0a1f5e08…`). The build in /Applications (21:51) has cdhash `0136c040…`. An ad-hoc signature gets a new cdhash on every rebuild, so macOS treated the new build as a different app. `AXIsProcessTrusted()` was false, the readers never started, and the Follow item showed a dash.
- **Second bug:** readers started only at launch or when you flip Follow. A grant given while Derby runs did nothing until a restart. Now the 2 s check starts the followed readers as soon as Accessibility is allowed.
- **Fix for later builds:** `build.sh` signs ad-hoc with `designated => identifier "app.derby.mac"`, so a grant should carry over to rebuilds. **To confirm** after Cathy grants this build once: the next rebuild should still be allowed.
- **The sidebar reader itself is fine:** at 22:07, with Grok Bot on this desktop, it saw 31 sidebar buttons, one of them `<bot>, Working`.
- Also, the Mac bulb is now F5C400, the identity bulb, to match the hub's night mode (cloud b548cbc).

## 2ad. The receipt prints at the bottom of the main list (Cathy, Dec 4; hub a1fbd7d)

- **Where it shows:** the receipt shows whenever the hub has one open: under the rows, out of a slot like the web's `.widget__slot`, using the web's print slide-out. With a receipt showing, the lawn's scroll area is capped at 230 pt so the rows stay in view.
- **How:** the same web view loads `/?mac=1&receipt=1`. A style the Mac app adds hides everything but the receipt, so `hub/page` is unchanged. The receipt's **Make a handoff** is caught and opens the handoff sheet for that chat. When you go back, the receipt is still there.
- **What changed in the code:**
  - End, Print and End session no longer switch to a sheet; the receipt follows the hub's `receipt`.
  - Closing the dropdown while one shows sends `receiptLater`.
  - The web view now accepts the first click (`FirstClickWebView`). Before, the first click on Done or Make a handoff only focused the panel.
- **Checked Dec 4** on test hub 47898 (test copy's readers off):
  - Print with 2 ready: receipt 1 under the rows, "Next receipt" (`design/riders/mac-receipt-in-list.png`, left).
  - Done: receipt 2 in the same spot, with Done (right).
  - Esc: dropdown closed, the receipt went back to waiting.
  - Make a handoff: opened the handoff consent sheet. That took two clicks before the first-click fix; I didn't re-run it after the fix.
  - After the fix, one click on Done removed the receipt.
- **The Reopen line:** at most once a day. When it first shows, and when you press Later, it stays quiet until the next 4 am. Saved in `relaunchQuietUntil`, so a restart keeps it.
  - Not seen live: Cathy's Claude app already runs with the flags, so the line had no reason to show. TEST-PLAN 6.4 has the command that brings it back for a test.

## 2ac. The pill's horse is the rider sprites (Cathy, Dec 4)

- The pill's middle horse now uses `RiderView` (design/riders), the same as the lanes. The drawn `HorseView` is left only as a fallback for a bare `swift build` with no sprites.
- **Whose silks:** the chat that most recently started working (largest `replyStartedAt`).
  - While anything works, it gallops with gallop D (100 ms frames, lift per stride, no cross-fade), without the lane speed streaks. The rim streaks are unchanged.
  - When nothing works, it shows that chat's your-turn pose, standing.
  - Before any chat has worked: Claude's your-turn pose at 50% opacity.
  - Reduce Motion: frame 1, no lift.
- **Checked Dec 4** on test hub 47898, with the test copy's Claude app and Grok readers off so real chats stayed out: idle → Claude Code and a Grok chat working (Grok newest: Grok silks, two different frames) → both done (Grok standing) → Reduce Motion while working (frame 1). Screenshots: `design/pill/pill-riders.png`, top to bottom in that order.

## 2ab. Clear on the receipts-ready note (hub 2eb8982)

- **Clear** sits after Print as a quiet text button and sends `hub.act("clearReady")`. The ready list empties without printing; the chats stay in `ended`, for handoffs.
- **Checked Dec 4** on test hub 47898: 3 ready (2 closed creative-tools chats + porty ended, with a receipt put back). The note read "3 receipts ready · porty, creative-tools (2)" (`design/riders/mac-ready-note.png`).
  - porty worked again under the same key: waiting 1 → 0, and the note count dropped with nothing new in the Mac app.
  - `DERBY_FORCE=dropdown-clear` pressed Clear: held 0, waiting 0, ended 3.
- Note for tests: a test copy's Grok reader reads the real Grok Bot window and posts to the test hub, so real bot names (`grok-app:…`) show up there next to the made-up ones.

## 2aa. One "receipts ready" note with Print (Cathy, Dec 4; hub 7d3748d)

- **The note:** `ClosedNote` and End session are gone from the dropdown. In their place is one note, "Receipt ready" or "N receipts ready", counting waiting + held.
  - Names are grouped like the web's `readyNote`: " · Terminal" and " · Codex" dropped, same name counted ("creative-tools (2)").
  - **Print** sends `hub.act("print")` and opens the receipt sheet. It ends nothing.
- **receiptLater:** when the receipt sheet closes any way except Done (Back, clicking away, Esc, a permission prompt opening) while the hub still has a receipt open, Derby sends `receiptLater`, so the receipt goes back on the ready list. That's what blocked the receipts at 00:02.
- **Pill:** a paper ticket with notched sides and the count, inside the left bend, while waiting + held > 0. The spoken label adds "N receipts ready".
- **End session** is only in the right-click menu, under Open Derby. It ends every chat and opens the receipt sheet.
- **Checked Dec 4,** test copy on test hub 47898 (`DERBY_FORCE=dropdown-print` presses Print):
  - Before: one running row, held 2, from two closed "creative-tools · Terminal" chats. The note read "2 receipts ready · creative-tools (2)" and the pill showed the ticket with 2.
  - After Print: the running row stayed, with held 0, queue 1 and a receipt open.
  - After Esc (key sent to the test copy): receipt closed, waiting 2, queue 0.
  - Screenshots: `design/riders/mac-ready-note.png` and `design/pill/pill-ticket.png`.

## 2aa. Grok Bot off this desktop: its files keep changing (Dec 6)

`desktop/grok-away-watch.swift`, run from the cloud session on Cathy's Mac (no Accessibility, so no Dock badge). Names and times only.
- **Away 14:31:18 to 14:38:12** (another desktop). Cathy sent porty a message at 14:31:16 (`send-journal`). porty's `transcript.replicas.<chat>` changed at 14:31:19 and 14:31:43, **while away**. Another bot's chat file changed at 14:35:17, also away (a bot working on its own).
- An earlier 8 s away stretch (14:27:11) also had chat-file writes.
- A reply can go quiet for about 25 s between writes, so "done" waits 45 s of quiet.
- "Grok Bot, M..." on the lawn was a real bot: Grok Bot's own bot, labelled `Grok Bot, Main Bot`. Rows now call it "Main Bot".
- **Built, then changed the same day:** learning which file is which bot by timing missed or mixed up bots when several worked at once (Grok writes a file a few seconds after Working clears). Cathy chose (Dec 6) to read Grok Bot's bot list instead: `…roster.last-roster` is JSON, `value.rows[]` with `id` = the chat file's id (21 of 21) and `name` = the sidebar name, except Grok Bot's own bot, which is `Grok Bot` there and `Grok Bot, Main Bot` in the sidebar (Derby: Main Bot). Derby decodes only `id` and `name`; the rows also carry `description` and `lastEntry.text` (a message preview), which are never decoded. Away or covered (80%+ hidden): a bot's file changes, so working; 45 s quiet, so done, your turn.

## 2z. Grok Bot run, Dec 3, 23:17 → Dec 4, 00:03 (reader log + file watcher)

**Part 1, Grok Bot on this desktop.** The reader followed each label change within about 1 s:
- porty: Working (23:44:10), Working + Unread activity, Unread activity, cleared (23:45:30), Working again (23:45:32).
- A second bot, Claude + Codex Connector: Working at 23:49:18, done at 23:54:11. It got its own row (joined, sent 1).
- Both rows ended at 00:01:56 and 00:02:47 from End session, which left a receipt plus 2 queued. Then porty worked again and got a new row.
- **Not confirmed:** the yellow and the bell on Cathy's screen. The log shows the states, not the sound.

**Part 2, files** (`~/Library/Application Support/Grok Bot/sand-client-persistence/`, names and times only):
- `send-journal` changes the moment a message is sent (23:48:38: 42 → 1754 → 42 bytes in under a second).
- `transcript.replicas.<conversation id>` is written several times while a bot works (e.g. 23:44:12, 23:48:39 to 23:49:08, 23:54:06 to 23:54:29).
- At 23:03:56, with the window away, nine transcripts were rewritten at once and all shrank. That looks like storage tidying, not a reply.
- **Not answered yet:** whether the writes continue while Grok Bot is on another desktop. Grok Bot left this desktop only for a few seconds at a time in this run.
- **Tying a file to a bot:** the file names carry a conversation id, not the bot's name. Mapping ids to bots would mean reading the roster file's contents, which we don't do. Timing alone is ambiguous: one transcript changed while both porty and the Connector were working.
- **Next:** a run with Grok Bot on another desktop for 2 minutes while a bot replies. Then decide whether "a transcript is being written" is enough of a working signal off-desktop, even without knowing which bot.

## 2y. Gallop option D (Cathy, Dec 4; matches web 4471f2f)

- **Frames:** 100 ms each, 0.4 s a stride (was 130 / 0.52). The per-lane offset is now (number × 137 ms) mod 400.
- **Lift:** the whole rider moves, not the streaks, with the same offset as the frames, linear in the sprite's 120 × 80 units scaled like the image: 0% → 0, 35% → up 6, 60% → up 4, 100% → 0 (web `@keyframes lbob`).
- **No blink:** one image per tick, with `.transaction { animation = nil }` on the rider, so the lane's 1 s glide animation can never cross-fade two frames.
- **Reduce Motion:** frame 1, no lift.
- **Checked Dec 4, 23:3x:** a test copy with one working Claude Code chat, 8 window captures about 40 ms apart. Every capture shows one crisp pose (no double legs) at different heights. Installed to /Applications.

## 2x. Gallop frames, dark dropdown, closed-chats note, ticket badge, green icon (Dec 4, one build)

- **Gallop:** while working, `RiderView` cycles `<service>-gallop-1…4.png`, 130 ms each (0.52 s a stride), using the full 450 × 300 canvas in the old horse frame.
  - Each lane is offset by (number × 137 ms) mod 520. The glide by time is unchanged. Reduce Motion: frame 1 only.
  - Speed streaks follow the web: M-6 30h-34, M-2 44h-46, M-8 56h-28 in horse units, white 55%, dashed 18 8, moving with the stride.
  - `build.sh` packs 25 PNGs into `Resources/riders/`: 20 gallop frames and 5 standing.
- **Always-dark dropdown:** `Carn` takes the `[data-theme="dark"]` values from tokens.css. That's paper 14170F, raised 1E2217, ink F3EBD8, turf 1F4A20, stripe 265627, riser 10300F, sky 121A1C, hill 1F3B24, awning FF5A4E / EDE6D6.
  - Outlines use `--line` 7F846A and hard shadows are black.
  - Text on yellow uses on-bulb 1B1A17. The main button is red-ink FF8A7F with 1B1A17 text.
  - The setup and first-run panels share `Carn`, so they're dark too.
- **Closed chats:** the hub's `state.held` (chats that ended on their own) shows a note at the top of the dropdown: "1 chat closed. Its receipt is ready when you end the session", with **End session**.
  - End session sends `endSession`, then opens the receipt sheet, where the receipts print one after another.
  - The pill shows a small ticket inside its left bend, and the spoken label adds "N receipts waiting".
- **Icon:** rebuilt from the green `derby-icon-1024.png` (107d6e0). Checked in /Applications/Derby.app at 23:20.
- **Screenshots:** `design/riders/mac-dark-dropdown.png` and `design/pill/pill-ticket.png`, from a test copy with made-up lanes and one closed Claude Code chat.
- Installed at 23:20. The grant carried over again ("trusted: yes").

## 2w. Rider sprites in the Mac lanes (Dec 4)

- **What changed:** `RiderView` (Rider.swift) draws `design/riders/<service>-working.png` while a lane works, and `-your-turn.png` on your turn or idle. Services are claude, chatgpt, grok and gemini; anything else uses `other-`.
  - The full 450 × 300 canvas goes in the old horse frame: 66 × 44 pt in the front row, with the same perspective scale behind. The 4-frame gallop is gone from the lanes.
  - The glide by time and the yellow bulb are unchanged. The pill's horse (option E) is unchanged too.
- **Packaging:** `build.sh` copies the 10 PNGs into `Contents/Resources/riders/`. A debug build reads them from the repo.
- **Speed streaks:** the Mac lanes never had them (the old horse only had its gallop frames), so none were added.
- **Screenshot:** `design/riders/mac-lanes.png` shows `lane-preview.png` beside the built dropdown, from a test copy on test hub 47898 with four made-up lanes: Claude your turn, ChatGPT idle, Grok working, Claude Code working.
  - Same scale and placement as the preview. Standing riders sit at the post on your turn.

## 2v. Accessibility that sticks, one Derby, reader logs (Dec 4)

- **Why the bundle-id requirement didn't help at first:** the only Accessibility entry was the 21:37 grant, tied to that build's cdhash. Cathy's later re-adds didn't save, and TCC.db didn't change after 21:37, likely because System Settings keeps one row per bundle id. TCC stores the requirement of the build you grant, so the new rule only counts once a build signed with it is granted.
- **Fix:**
  - `tccutil reset Accessibility app.derby.mac`, which cleared every Derby entry.
  - Cathy granted /Applications/Derby.app once, at 22:21:44. TCC now stores `identifier "app.derby.mac"`.
- **Carry-over checked:** a rebuild at 22:37 got a new cdhash (`2a9ba728…`). It still logs "trusted: yes", and the TCC row is unchanged (22:21:44). **No Developer ID needed.**
- **One Derby:** `build.sh` quits Derby, installs into /Applications/Derby.app, removes `build/Derby.app` (unregistered from Launch Services), and opens the installed copy. Only `build/Derby.zip` stays in `build/`.
- **Logs:** `/usr/bin/log show --predicate 'process == "Derby"' --last 5m`. Use the full path, because `log` is a shell function in Cathy's zsh.
  - Lines go through `os.Logger` and are marked public. NSLog text showed as `<private>`.
  - At start: "Derby started, Accessibility trusted: yes/no" and "Grok reader on, trusted: …, Grok Bot running: yes (pid)".
  - When the reader sets `AXManualAccessibility` on a new Grok Bot pid.
  - Each sidebar change: the button count and every bot with Working or Unread activity. Bot names and states only.
  - At 22:37:01: "33 sidebar buttons; porty: Working".
- **Pill:** permission prompts, then working chats (newest reply first), then your turn (newest first), then the rest. A chat that just started working always gets a place, and the oldest your-turn goes to "+N".

## 2t. Reopen the Claude app with the desktop flags (Cathy OK'd, Dec 4)

Built in `Relaunch.swift`. A check every 2 s: Follow the Claude app on, Accessibility allowed, Claude running, its command line (`ps -ww -o command=`) missing any of the three flags, and Later not pressed this run → one line at the top of the dropdown with Reopen now and Later.
- **Reopen now** is hidden while the Claude app's Stop button shows. That's the last value seen, and it's kept while the window is out of sight. Any page counts, Code sessions included.
- **Reopen:** `terminate()` (the app's normal quit) and up to 10 s for it to exit, then `openApplication` with the flags, in the background. If it doesn't quit in time: "The Claude app didn't quit within 10 seconds, so Derby left it open", with OK.
- **Grok Bot** is never reopened.
- **Checked Dec 4:** the running Claude app (pid 2591, opened with the flags earlier) reads as flagged through `ps`, so no line shows.
- **Still to run on Cathy's Mac:**
  1. Quit the Claude app and open it normally from the Dock or Finder. The line should show in the dropdown within 2 s.
  2. Start a reply. Reopen now should hide, and come back when the reply ends.
  3. Click Reopen now. Claude should quit normally and reopen, and the line should go away.
  4. Start a regular chat reply and move Claude to another desktop until it finishes. The row should go to your turn with one bell.
  5. Later: quit and reopen Claude normally again, then click Later. It shouldn't ask again until Derby restarts.

## 3. Class test (Dec 5)

Follow PRD §14. Record what people said and did, not scores.
