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
1. **The island:** a black island at the notch with horses in silk colors and Derby's look. It drops down into the dropdown described in item 2. The rows follow these rules:
   - A chat gets a row only once you send a message in it.
   - Quiet for 1 hour: it leaves and its receipt waits.
   - Quiet for 4 hours: the next activity starts a new session.
2. **Dropdown, Agent Huddle style:**
   - **Each row:** horse with a status badge, chat name, current step, jump-to arrow, and ✕ (End).
   - **Click a row:** it opens to show Claude's checklist.
3. **Claude Code, live on any desktop:** status, current step, checklist, jump to its Terminal tab, and **Allow / Deny** permissions from the island (Mac only).
4. **ChatGPT and Claude in Arc, live on any desktop,** through the extension. This needs the console snippet from Cathy.
5. **Claude app:** tracked while its window is visible. On another desktop, the row says "can't see this chat right now", plus a suggestion to open the chat in the browser so Derby can follow it.
6. **Receipt and handoff:** End opens a calm receipt with one bar, one sentence, one prompt to try, and Make a handoff. The handoff uses the six-point format.
7. **Bell** once when a chat becomes your turn.
8. **Backup demo:** a recorded screen video of the real thing, plus the web demo with made-up data, in case live fails in class.

### Should (only after every must works)
- The relaunch test for the Claude app (a setting that keeps hidden windows updating). Report the result; ship it only if it doesn't add friction.
- Codex sessions, read from Codex's own session files.
- Jump-to for the Claude app and browser tabs.

### Not in this version (say so on the "next" slide)
- Live tracking of the Claude or ChatGPT apps while they're on another desktop. No tool can see them; the apps stop updating when hidden.
- Answering Claude's questions from the island.
- Grok Bot, Windows, App Store.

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
| Thu Dec 3 | Sync, then the row rules, receipt in the lawn window, Derby look | Relay, hub → relay, ntfy, calmer receipt | Run the ChatGPT snippet |
| Fri Dec 4 | Dropdown (Agent Huddle style), ChatGPT fix | Relay tests, help on the phone data | Make free accounts for the relay and ntfy |
| Sat Dec 5 | Permissions (Allow / Deny), fixes | Fixes | **Quick test with 3–5 classmates** (PRD §14) |
| Sun Dec 6 | Fixes from the test. **Mac features freeze at 6 pm** | Deploy relay (with Cathy's OK) | Record the backup demo video |
| Mon Dec 7 | Bug fixes only. Start the iPhone app shell | Help with slides | **Mac slides done** |
| Tue Dec 8 | iPhone: pairing and the track list (after class) | | **Present Derby for Mac** |
| Wed Dec 9 | iPhone: relay and buzz. **Phone features freeze at 6 pm** | | **Phone slides done** |
| Thu Dec 10 | | | **Present Derby for iPhone** |

## Decisions still open

- **Handoffs and prompt swaps need the Claude API.** That means an API key, billed separately from Cathy's Claude subscription, and deploying the two functions. Alternative: show them with the demo data only. Cathy decides by Sat Dec 5.
