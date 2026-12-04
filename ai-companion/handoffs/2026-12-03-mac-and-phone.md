# Handoff: Derby, Mac island + iPhone app - Dec 3, 2026

For the Claude Code session on Cathy's Mac. Format: Cathy's six-point handoff.

**Start here:** read this file, then `../CLAUDE.md`, `../desktop/HANDOFF.md` (the original Mac brief), `../hub/README.md` and `../TESTING.md`. Check the current files before changing anything, then continue from **6. Next steps**.

Deadlines and the agreed must / should / not-now lists: **`../SCOPE.md`**. Mac final Tue Dec 8, iPhone final Thu Dec 10. Keep the web demo and the browser extension working the whole time as the fallback.

---

## 1. Goal

Derby shows every AI chat Cathy has going, wherever it runs, so she stops checking tabs. It comes as two apps she downloads:

- **Derby for Mac:** a corner/notch island that tracks Claude Code, browser chats (ChatGPT, Claude, Grok) and the Claude desktop app.
- **Derby for iPhone:** a view-only tracker that shows the same tracks anywhere and buzzes when it's her turn.

The Chrome extension stays as an **invisible sensor** for browser chats. Nobody should need to click it.

## 2. Where things stand

**Working:**
- **Hub** (`hub/server.mjs`, port 47800, 127.0.0.1 only): owns the session and serves the lawn page.
- **Claude Code tracking** through hooks: works on any desktop, and was tested with a real Claude Code run.
- **Handoffs** now use the six-point format (cloud session, commit `af045f6`).
- **Handoffs and prompt swaps from real chats:** the hub serves `/api/handoff` and `/api/suggest` with Cathy's key on her Mac (`hub/README.md`). The island's End should open the receipt in the lawn window, which already calls these. No deploy.
- **Island app shell** (`desktop/Derby/`, built by the previous Mac session):
  - Compact: horses in silk colors, and the Claude Code horse gallops while it works.
  - The right side shows how many chats are running, or "Your turn".
  - Expanded: one track per chat with a where-it-lives icon, plus Open and End.
  - Derby starts the hub itself, or uses a hub that's already running, and stops it on quit.

**Previous Mac session's results** (commits `6c43559` and `91f6b6f`, which may not be pushed yet):
- Claude app through Accessibility: readable. The "Stop response" button shows while a reply is written. Seen about 10 times.
- Claude app on another desktop: the window stays reachable, but **the app stops updating its contents** until you come back. Seen from 12:01 to 12:16 with no change; it caught up within a second of returning.
- ChatGPT in Arc: the extension reaches the hub, but the ChatGPT reader doesn't recognise the real page, so every tab shows "can't read this chat". It needs the output of the console snippet in a ChatGPT tab. Ask Cathy to run it; resend the snippet if she doesn't have it.
- Relaunching the Claude app with a Chromium flag to keep hidden windows updating: **not run yet**. Expected result: it only lasts for that launch. Low priority.

**Not checked yet:** the bell and yellow pulse on a real finish, Reduce Motion, Start at login, the Connect Claude Code menu item, and Open for each kind of chat.

**Cathy's own testing found:**
- Chats from days ago still showing.
- Too many rows: 12 unreadable ChatGPT tabs showed as "+10".
- No receipt appeared after End.
- The island didn't look like Derby yet.

## 3. Files involved

| Path | What |
| --- | --- |
| `desktop/Derby/` | The Mac island app (Swift). Mac session owns it |
| `desktop/ax-probe.swift` | Accessibility check |
| `hub/server.mjs`, `hub/claude-code-hook.mjs`, `hub/install-claude-code-hooks.mjs` | Hub and Claude Code hooks. **Cloud session owns `hub/server.mjs` this week** (relay, ntfy). Tell Cathy if you need a change there |
| `extension/content/sites/chatgpt.js` | ChatGPT reader selectors. Fix here after the snippet |
| `extension/shared/` | Lawn, receipt and handoff (web code shared by everything). Cloud session is redesigning the receipt |
| `design/inspo/` | Island inspiration (Live Activities and Dynamic Island) |
| `TESTING.md` | Every test result goes here |
| `phone/` (new) | Derby for iPhone (SwiftUI). Mac session owns it |
| `relay/` (new) | Free cloud relay for the phone. Cloud session builds it |

## 4. What changed (decisions since the last brief)

1. **Two apps, Mac and iPhone.** The extension is only a sensor.
2. **One sensor per source, chosen by reliability:**
   - Claude Code: hooks.
   - Browser chats: the extension (works on any desktop).
   - Claude and ChatGPT desktop apps: Accessibility, only while visible. On another desktop the row says "Can't see this chat right now. It's on another desktop." Never show an old working or done state as current.
   - Browsers are **never** read through Accessibility.
3. **Fewer rows:**
   - A chat gets a row only after Cathy sends a message in it during this session.
   - **Changed Dec 3 (Cathy):** a row stays until the end of the day (4 am), then leaves quietly and its receipt waits. No 1-hour rule, no "new session" after 4 hours.
   - Rows Derby can't read never count as running. Show at most one quiet "can't read N chats" note.
4. **Island dropdown in the style of "Agent Huddle" (@alextsoi_ai),** in Derby's look. See step 6.3.
5. **Permissions from the island: YES, Mac only.** This is the first time Derby acts rather than only reads, and only for Claude Code.
6. **To-do list: checklist only.** Expanding a row shows Claude's to-do list. No "5 of 7" count on the row, no progress bar.
7. **iPhone app:**
   - View-only, built with a free Apple account. Xcode installs it on Cathy's phone; reinstall every 7 days. No App Store, no iCloud, no Apple push.
   - Updates **anywhere** through a small free relay. The Mac sends only chat name, service, state and surface, never chat text. A pairing code links the phone to her Mac.
   - **ntfy alerts: yes.** On "your turn", the Mac posts to a private ntfy topic and her phone buzzes through the free ntfy app.
   - Nothing gets deployed without Cathy's OK.
8. **Receipt** (cloud session): calmer.
   - One bar for her words vs the AI's words, with one sentence under it.
   - One prompt swap.
   - One button: Make a handoff.
   - Details fold away.
   - The island's End opens the receipt in the full lawn window.

## 5. What failed, and why (do not repeat)

- **Working in a cloud session for Mac work.** Cloud sessions run on Linux and can't see her Mac or build Swift. Always run `claude` in Terminal inside `~/creative-tools`.
- **`/opt/homebrew/bin/node` is broken** on her Mac (missing library). Use the shell's Node (nvm).
- **Accessibility only lists windows on the current desktop.** The Claude app also stops updating when hidden, so an observer alone doesn't fix it.
- **Browser "readable" verdicts from Accessibility were false positives.** It was reading menu items, not chats.
- **Matching app names by prefix** caught "Grok Bot", which is a Cursor app, not xAI. Match names exactly.
- **Committing before running tests.** Run `npm test` first, every time.
- **Arc has no side panel.** The extension icon opens a window instead, and the island replaces this anyway.
- **Committing without pushing.** The cloud session can't see unpushed work, and both sessions share branch `claude/vibrant-pasteur-hbap0m`. Push after each step.

## 6. Next steps

**6.1 Sync first.** Commit anything uncommitted, then `git pull origin claude/vibrant-pasteur-hbap0m` (merge, don't rebase), run `npm test`, and push.

**6.2 Fix what Cathy's testing found.** Record each fix in TESTING.md.
1. Clear the old session, then apply the row rules from decision 3.
2. End on any row shows its receipt in the full lawn window (WKWebView of the hub page).
3. Give the island Derby's look: the horse drawing from `design/`, silk colors, the yellow finish bulb, and Big Shoulders and Atkinson Hyperlegible fonts, all inside the black island.

**6.2b Horse button says two things at once (Cathy, Dec 3 video).** **Done Dec 3 (Mac session, `999410a`, TESTING §2g).** Today `LauncherButton` stops the horse whenever any chat is your turn, so with 1 waiting and 2 running it shows a still horse and a tiny dot. Cathy read that as "nothing is running". Split the two signals:
- **Horse = the AI.** Gallops while any chat is working, even if another one is waiting on you. Stands only when nothing is working. Dimmed when there are no rows.
- **Bulb = you.** When any chat is your turn, the button grows into a short pill: horse on the left, a lit yellow bulb with the number waiting on the right (e.g. "1"). One pulse when it lights, the bell once. Back to the circle when nobody's waiting.
- Reduce Motion: no gallop; show a small static "running" mark instead (three silk-colored ticks) so running still reads.
- Keep the VoiceOver label (`model.spoken`) matching: "2 running, 1 your turn".

**6.2c Cathy's Dec 3 asks (video 1:45 pm).** **Done Dec 3 except Projects (Mac session, `402a2dc`, TESTING §2h).** Everything in SCOPE.md "Must" is due Tue Dec 8, Allow / Deny and projects included.
- **Click, not hover.** Clicking the horse button opens and closes the Derby window; nothing opens on hover. Click a row to expand it.
- **Receipts only when Cathy ends something** (End on a row, or End session). The hub now puts each day away at 4 am (`Session.rollover`, cloud session). That also cleared the old Nov 25 receipt she saw.
- **Bundle Node in Derby.app** (`build.sh`): copy the `node` binary she builds with, plus `hub/`, `api/`, `extension/shared/` and `node_modules/@anthropic-ai/sdk`, into `Contents/Resources`, and start the hub with that `node`. Then nobody needs Node installed. Check it runs from a copy of the app on the Desktop with nvm's Node off the PATH.
- **First-run screen:** once, "Want web chats too? Add the browser extension" with a button. For now the button opens short steps for loading the extension (no Chrome Web Store until Cathy says so).
- **Projects:** the cloud session builds the hub side (projects in `~/.derby`, handoffs saved to a project, SessionStart hook offering the last one). The Mac side asks "Which project?" once for non-Claude-Code chats. Wait for `hub/README.md` "Projects" before building it.

**6.3b Hub side of 6.3: done (cloud session, Dec 3).** As specified above: `lane.todos` from TodoWrite, `lane.permission = {id, tool, detail}`, `POST /api/permission {id, decision: "allow" | "deny" | "terminal"}` with header `x-derby-mac` from `~/.derby/mac-token` and no Origin, the `PermissionRequest` hook (`hub/claude-code-permission.mjs`, not async, timeout 120), and hooks installed with `process.execPath`. Cathy must re-run `install-claude-code-hooks.mjs --write` once. **Still to test in a real Terminal:** no answer falls back to the normal prompt, and what happens if she answers in Terminal while the hook waits. TodoWrite's real payload shape is unchecked.

**6.3d (cloud session, Dec 3):** `update_plan` (any tool ending in `update_plan`) now fills `lane.todos`: full `{items}` lists replace it; `{advance}`, `{done: [n]}` and `{start: n}` update it, counting items from 1 (a guess; check on a real run). The hub page opens straight into the handoff editor (after the consent sheet) with `?handoff=<lane id>`, e.g. `/?mac=1&handoff=<id>`.

**6.5a Projects: hub and web side done (cloud session, Dec 3).** See `hub/projects.mjs` and `hub/README.md` "Projects".
- Each lane in `/api/state` carries `project: {id, name, last}`, where `last` is the newest handoff: `{at, task, fields: {goal, standing, links, changed, failed, nextStep}, markdown}`. No `project` means Derby should ask.
- The snapshot also has `projects: [{id, name, folder, note, last}]` and `settings: {handoffIntoClaudeCode}`.
- `POST /api/projects`: `{action: "assign", laneId, projectId | name}`, `{action: "setting", key: "handoffIntoClaudeCode", value}`, plus `note`, `rename` and `saveHandoff`.
- Web side: the handoff editor asks "Which project is this?" and saves to it. A lane in a project with a handoff shows "Last time in <project> · Next step: …" and **Copy last handoff**. The hub page footer has the switch "Start Claude Code with the project's last handoff" (off by default).
- **Mac side to do:** in the opened lane, show "Last time · next step" and Copy last handoff when `lane.project.last` exists. For a lane with no project, one quiet line, "Which project?", with a menu of `projects` plus "New project…", calling `assign`. Put the Claude Code switch in the menu bar menu too.

**6.3c Cathy, Dec 3 (screenshot of the dropdown): the dropdown should BE the lanes.** She wants the horse tracks themselves, not a list with small horse icons, and each lane opens in place when clicked.
- Each row is a lane: a strip of turf with the horse placed by state (gate, running, at the lit bulb), the chat name, where it lives, and the current step.
- **Hover = a quick look, nothing opens or covers anything:** the lane brightens, the full step shows (no cut-off name), and ↗ and ✕ fade in. Hover on the horse button: a small label, "2 running · 1 your turn".
- **Click = open it:** the lane drops open in place, and the lanes below slide down. Inside: the checklist, the last prompt, Open / Handoff / End. One lane open at a time; click it again to close.
- **Needs permission opens by itself** (Cathy wants to test this): yellow border, horse waiting at the bulb, the command, and Allow / Deny / Open in Terminal at the top of the opened lane.
- The full Derby window is for receipts and handoffs only.

**6.3 Island dropdown, Agent Huddle style:**
- **Each row:** a horse in its silk color with a small status badge (running / your turn / needs you), the chat name, the current step from the hooks, and on the right a jump-to arrow and ✕. ✕ is End: the row slides out and its receipt waits.
- **Click a row:** it expands to Claude's to-do list from the TodoWrite tool in the hook payload. Filled check for done, hollow circle for pending. No count on the row, no progress bar, no live terminal output.
- **Jump-to:** goes to the Terminal tab, Claude app session or browser tab. Check how OpenNotch (github.com/sanjeev-ragunathan/opennotch) finds the Terminal tab.
- **Permissions: YES.**
  - Use Claude Code's documented permission hook. **Check the exact hook output format in the Claude Code docs before building.**
  - When Claude needs permission, the row gets a yellow border and "needs permission" with **Allow / Deny / Open in Terminal**.
  - If Cathy doesn't answer, fall back to the normal Terminal prompt.
  - Mac only, never through the phone or relay.
  - The hub endpoint that answers permissions must accept requests from the Mac app only.
- **Inline question answers:** check first whether hooks can answer Claude's questions. Report back; don't build yet.
- Keep everything else calm: no extra text, one idea per state.

**6.3 status (Mac session, Dec 3):** the dropdown is built in `desktop/Derby/Sources/Derby/Dropdown.swift` (TESTING §2i). Click the button → dropdown; End or "Open full Derby" → the full window with the receipt. It already draws `lane.todos` and `lane.permission` when the hub sends them. **The hub side is the cloud session's (`hub/`)** and is specified here, checked against the Claude Code hooks docs (code.claude.com/docs/en/hooks):

- **To-do list → `lane.todos`:** `[{ content, status: "pending" | "in_progress" | "completed", activeForm? }]`, replaced whole on each update. The docs don't give TodoWrite's `tool_input` shape, and newer Claude Code may use TaskCreate / TaskUpdate instead. **Log one real PreToolUse payload for each first**, then map it.
- **Permission hook:** add a `PermissionRequest` entry to `install-claude-code-hooks.mjs`, **without `async`** (an async hook can't decide), with a `timeout` of about 120 s. The hook POSTs the payload to the hub and waits for the answer, then prints:
  `{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}`, or `"behavior":"deny"` with a `message` such as "Denied from Derby".
  With no answer it prints nothing and exits 0. The docs don't say what Claude Code does then. **Test that it falls back to the normal Terminal prompt before shipping**, and test what happens when Cathy answers in Terminal while the hook is still waiting (also undocumented).
- **While the hook waits:** the hub sets `lane.permission = { id, tool, detail }`, where `detail` is the Bash command or the file path, never file contents. It clears it on answer, on timeout, or on the next PostToolUse or Stop for that session (answered in Terminal).
- **`POST /api/permission {id, decision}`, from the Mac app only:** at start, the hub writes a random token to `~/.derby/mac-token` (mode 600). The route requires header `x-derby-mac: <token>` and refuses any `Origin` (extension, page). It is never forwarded to the relay or the phone. `Hub.answer` in the Mac app already sends this.
- **Hook command without Node installed:** the installer writes `node "…/claude-code-hook.mjs"`. Use `process.execPath` so the hook runs with the Node that ran the installer (the packed one when it comes from Derby.app).
- **Jump to the Terminal tab:** the hook can record its TTY (`ps -o tty= -p <parent pid>`) as `lane.tty`. The Mac app would then use AppleScript to select that Terminal tab. **That triggers macOS's Automation permission prompt (a Mac privacy setting), so ask Cathy first.** For now, ↗ only brings Terminal forward.
- **Answering Claude's questions (check only, not in this version):** possible. A synchronous PreToolUse hook on `AskUserQuestion` returns `permissionDecision: "allow"` plus `updatedInput` holding the questions and `answers: { "<question>": "<option label>" }`.

**6.4 ChatGPT reader.** Selectors fixed from Cathy's snippet (cloud session, Dec 3; see TESTING.md). Reload the extension and the ChatGPT tabs in Arc, check a chat at rest and while working, then test the background-tab delay: does ChatGPT finishing get caught when its Arc tab has been in the background for 5+ minutes?

**6.5 Derby for iPhone** (`phone/`, SwiftUI, after 6.2 and 6.3 work):
- A list of tracks with the same horses and silk colors, "Your turn" highlighted, and a where-it-lives icon. View-only.
- Pairing: enter the code the Mac app shows.
- Reads from the relay (the cloud session is building `relay/` and the hub side). Until the relay is deployed, read from the hub over the same Wi-Fi for testing.
- Install with Cathy's free Apple account through Xcode.

**6.6 Before Dec 5:** write a short "what to try" list for the class test in TESTING.md (PRD §14).

**Mac status, Dec 4 (Mac session).** Done and pushed:
- Set up Derby screen (TESTING §2n): Claude Code, Claude app and Grok app switches, plus the API key field.
- AppReader with a profile per app.
- Carnival look with the stepped lawn (§2o).
- `build/Derby.zip` for a second account (§2p).

**Still open:**
- **The Grok app reader's profile is a placeholder.** The only Grok app on this Mac is "Grok Bot" (`com.anysphere.sand`, Electron, URL schemes `grokbot` and `sand`). Cathy needs to confirm it's her Grok app, then open it with a reply running while `grokwatch.swift` (Mac session scratchpad) or `desktop/ax-probe.swift` runs, to get the bundle id, the Stop label and the chat paths.
- **Hub (cloud session):**
  - Re-read `~/.derby/anthropic-key` when there's no key yet.
  - `/api/chat` with surface "app" shouldn't mark the browser extension as connected.
  - A receipt-only page mode.

