# Derby: what ships, and when

Agreed with Cathy on Thu Dec 3, 2026. Both Claude sessions build to this list. Anything not here waits until after the finals. If something on the "must" list is at risk, tell Cathy the same day; don't quietly swap it for something else.

| Deliverable | Slides done | Presented |
| --- | --- | --- |
| **Derby for Mac** (Web Tools for Creative Work final) | Mon Dec 7 | **Tue Dec 8** |
| **Derby for iPhone** (Mobile App Development final) | Wed Dec 9, Thu morning at the latest | **Thu Dec 10** |

Quick test with classmates on **Sat Dec 5** uses whatever works by then.

---

## Derby for Mac (Tue Dec 8)

### Must
1. **The horse button:** a small black draggable button with horses in silk colors and Derby's look (Cathy chose this over the notch island on Dec 2: the island had too little room; reconfirmed Dec 3). **Clicking** it opens and closes the dropdown described in item 2 (not hover: hover was hard to use, Cathy Dec 3); End and Handoff open as sheets inside the dropdown (one window, Dec 3). The rows follow these rules:
   - A chat gets a row only once you send a message in it.
   - When its chat closes, it leaves at the end of the day (4 am), quietly, into its project. Nothing prints. A chat that's still open at 4 am keeps its row (Dec 6). (Hub does this since Dec 3.)
   - **Receipts show only when Cathy asks:** End (✕) on a row prints one. A chat that ends on its own (tab closed, Claude Code quit) never pops a receipt; it joins one "receipts ready" note with **Print** and **Clear** (Dec 4). End session (right-click menu) ends every row.
2. **Dropdown, Agent Huddle style:**
   - **Each row:** horse with a status badge, chat name, current step, jump-to arrow, and ✕ (End).
   - **Click a row:** it opens to show Claude's checklist.
3. **Claude Code, live on any desktop:** status, current step, checklist, jump to its Terminal tab, and **Allow / Deny** permissions from the island (Mac only).
4. **ChatGPT and Claude in Arc, live on any desktop,** through the extension. This needs the console snippet from Cathy.
5. **Claude app:** tracked while its window is visible. On another desktop, the row says "can't see this chat right now", plus a suggestion to open the chat in the browser so Derby can follow it.
6. **Receipt and handoff, from the real chat:** End opens a calm receipt with one bar, one sentence, one prompt to try, and Make a handoff. The handoff uses the six-point format. Both are made from the real chat, free with no key: the person's own Claude Code writes them (Dec 4 decision; an API key is optional). No made-up chats outside the clearly labelled demo.
7. **Bell** once when a chat becomes your turn.
8. **Backup demo:** a recorded screen video of the real thing, plus the web demo with made-up data, in case live fails in class.
9. **Projects and handoffs that carry over** (Cathy, Dec 3: "every feature we discussed has to be done by Tuesday"):
   - Every chat belongs to a project. Claude Code: by folder. Other chats: Derby asks once, with the last project preselected.
   - Make a handoff saves it to the project.
   - Next time a chat starts in that project, Derby offers the last handoff: Claude Code gets it at start through the SessionStart hook (off until Cathy switches it on once in Settings; Cathy, Dec 3); web and app chats get "Copy last handoff".
10. **First-run screen:** Derby opens once with "Want web chats too? Add the browser extension" and a button. Until the extension is on the Chrome Web Store (needs Cathy's OK and a $5 account), the button opens short steps for loading it.
11. **Desktop apps on any desktop** (Cathy, Dec 4: "this tool would be dumb if everything had to exist on one desktop"). Try relaunching the Claude app and Grok Bot with Chromium's backgrounding switches off so their windows keep updating on other desktops (TESTING.md has the freeze this has to beat). If an app ignores the switches, say so plainly and keep "can't see this chat right now" for it.
12. **No Node needed:** Derby.app carries its own Node inside, so classmates can run it on Sat Dec 5 without installing anything.

### Should (only after every must works)
- App icon and menu bar icon (horse in a silk color, yellow bulb).
- Codex sessions, read from Codex's own session files.
- Jump-to for the Claude app and browser tabs.
- **Cloud Claude Code sessions, through the relay** (Cathy, Dec 4: chose the relay over reading the window). A hook in the cloud session posts its state and step (never text) to the relay; the hub picks it up like a Terminal chat. Works whatever is on screen. Status only: no Allow / Deny for cloud sessions.

### Not in this version (say so on the "next" slide)
- Grok Bot on another desktop or covered: its window stops updating, so its row says "can't see this chat right now" (the Claude app keeps updating with Derby's launch switches, must 11). The read-only Dock-badge and file experiments may change this.
- Answering Claude's questions from the island.
- Windows, App Store.

---

## Derby for iPhone (Thu Dec 10)

### Must
1. **SwiftUI app** on Cathy's iPhone, installed with her **free** Apple account through Xcode. It needs reinstalling every 7 days.
2. **Pairing:** type the code the Mac shows, and the phone links to that Mac.
3. **Your tracks, view-only:** the same horses and silk colors, "Your turn" highlighted, and an icon for where each chat lives.
4. **Works anywhere** through a small free relay. The Mac sends only chat name, service, state and where it lives, never chat text.
5. **Buzz on "Your turn"** through the free ntfy app.

### Should
- Receipts on the phone (read-only).
- A setting to hide chat names, so the relay only knows "Claude chat 1".

### Not in this version
- Live Activities and the iPhone's Dynamic Island. Updating them while the app is closed needs Apple's paid push.
- Actions from the phone (End, Allow / Deny).
- App Store or TestFlight.

---

## Schedule

| Day | Mac session (Terminal on Cathy's Mac) | Cloud session | Cathy |
| --- | --- | --- | --- |
| Thu Dec 3 | Sync, then the row rules, receipt in the lawn window, Derby look | Handoffs and swaps through the hub (done), relay, hub → relay, ntfy, calmer receipt | Run the ChatGPT snippet. Sign in or save an API key, set a spend limit |
| Fri Dec 4 | Dropdown (Agent Huddle style), ChatGPT fix. Done early: iPhone pairing and live tracks | Relay online-ready (signed keys), cloud sessions through the relay | Make free accounts for the relay (Render) and ntfy; OK'd the relay going online |
| Sat Dec 5 | Permissions (Allow / Deny), fixes | Fixes | **Quick test with 3–5 classmates** (PRD §14) |
| Sun Dec 6 | Fixes from the test. **Mac features freeze at 6 pm** | Deploy relay (with Cathy's OK) | Record the backup demo video |
| Mon Dec 7 | Bug fixes only. Start the iPhone app shell | Help with slides | **Mac slides done** |
| Tue Dec 8 | iPhone: pairing and the track list (after class) | | **Present Derby for Mac** |
| Wed Dec 9 | iPhone: relay and buzz. **Phone features freeze at 6 pm** | | **Phone slides done** |
| Thu Dec 10 | | | **Present Derby for iPhone** |

## Decisions

- **Dec 3: real chats, with the Claude API.** Handoffs and prompt swaps are made from real chats. The calls run from the hub on Cathy's Mac with her own key; nothing is deployed. Cathy sets a spend limit in the Console.

- **Dec 3: rows stay until the end of the day (4 am),** then leave into their project. No "1 hour quiet" rule and no "new session" after 4 hours. A row's receipt and handoff wait for her. This replaces Mac must 1's row rules.

- **Dec 4: carnival look everywhere,** with the lanes overlapping like the original lawn (`design/looks/`, carnival). Cathy uses the **Grok app**, not grok.com, so the Grok app gets an Accessibility reader like the Claude app. The extension stays for browser chats. Handoffs and prompt swaps stay free with no key: the person's own Claude Code writes them, or Derby copies a request to paste into the chat itself (an API key is optional). Before more editing, Cathy walks the whole journey as a new user, from download to use, to find friction.

- **Dec 4: the pill is option E, "the rim is the track"** (`design/pill/pill-options.html`). The horse stays in the middle of the pill, galloping while anything works. The pill's edge is the course: each chat is a short silk streak running clockwise round the rim, by time, finishing at the top right. Your turn glows yellow there.

- **Dec 4: the relay goes online** (Cathy: "lets do the relay"), for the iPhone and for cloud Claude Code sessions. Only names, services, states and steps pass through it, never chat text.

- **Dec 4: the receipt prints at the bottom of the main list (Cathy).** It slides out of a slot under the rows like a ticket from a machine, with the lawn and rows still in view above it. No separate sheet and no "< Lanes". Buttons: Make a handoff and Done; only Done takes it away, and the next receipt prints in the same spot. Closing the dropdown while one shows puts it back on the receipts-ready list.

- **Dec 6: the row card is lighter, and permissions offer Always allow** (Cathy: handoff in the card "makes everything more overwhelming"; "what if they're not even looking at the terminal and don't know there's multiple options?"). The card shows the question, what you asked, Open and End. Make a handoff is only on the receipt; "Last time in <project>" shows only while a chat is new and nothing waits on you. Permission choices: every one Terminal shows, one per line in its order (Allow, Always allow …, Allow all edits in this chat, Allow and switch to auto mode, Deny), with Claude's plain-English line above the command. "Tell Claude what to do instead" opens Terminal.

- **Dec 6: projects are out of the demo** (Cathy: "lets forget 9 and the projects idea for now i think its too much"). The code stays; the demo doesn't show it.
- **Dec 6: the receipt is about using tokens better** (Cathy: "how their interactions with AI were calculated into tokens, and how next time they can utilize their tokens better with either suggesting skills or better prompts, and then also the handoff situation"). Three parts: Where the tokens went (re-reading the chat, new text, replies; bars, no percentages), Next time (up to 3 tips tied to that chat: hand off sooner, make a repeated ask a skill with a copyable draft, say more in the first message, point to a file instead of pasting; the shorter-prompt finder stays behind consent), and Make a handoff. Claude Code numbers are **Counted** from its own transcript on the Mac; browser and app chats stay ≈ Estimate. Same day, after trying it: Details and "Find shorter prompts" are gone (Cathy: Details "doesn't actually work"; the call to action should be to copy). "Say more in the first message" now shows your first message with what you added later, with Copy prompt. Grok bots and Claude app chats send Derby no text, so their receipts say Not available and give no tips. Later the same day: "Make it a skill" became a skill for the bigger area (Cathy: "if they were struggling with design a lot, then they would make a design skill"): the area at least 4 of your messages were about (design, writing, debugging, testing, build and ship, data), with your own words there as the skill's rules. A new receipt opens at its top in the Mac app.
- **Dec 6: a chat that's still open at 4 am keeps its row** (Cathy: "i left it open so … when i type back in it it has to come back bc im working on it"). Only chats that closed leave at 4 am.

- **Dec 4: the "Reopen the Claude app" line asks at most once a day.** Later lasts until 4 am, even if Derby restarts.

- **Dec 4: Make a handoff shows a .md file right away, with Download** (Cathy: "it should just create an md file that they can download … the whole point is context"; "shouldn't there be a download button?"). No send screen: nothing leaves the Mac. The file is copied from the chat, not summarized: the first message as the goal, where it stopped, the checklist, files changed, and every prompt and reply (Claude Code chats from their own transcript on the Mac). Download saves it to Downloads; it's kept as the project's last handoff either way. The AI-written six-point note stays as a second choice ("Write a summary with AI").

## Still to confirm with Cathy

- **Your-turn dot:** fully yellow, or its silk color with a yellow glow.

Projects and Allow / Deny are both musts for Tue Dec 8 (Cathy, Dec 3).
