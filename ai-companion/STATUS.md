# Derby: where every feature stands

One list for what's left before **Tue Dec 8** (Mac) and **Thu Dec 10** (iPhone). Updated by whichever session changes something. Built from SCOPE.md's musts and what Cathy has tested in TEST-PLAN.md.

**Works** = Cathy saw it work. **Built** = done in code, checked by a session, not yet tried by Cathy. **Broken** = Cathy saw it fail and it isn't fixed yet. **Not built** = not done.

Last updated: Wed Dec 9.

## Derby for Mac: musts

| # | Feature | Status | Next |
| --- | --- | --- | --- |
| 1 | Horse button, dropdown, row rules | **Works** | Dec 6: a chat still open at 4 am keeps its row (**Built**, TEST-PLAN 10.2) |
| 1 | Receipts only when asked; "receipts ready" note with Print / Clear | **Works** (✕ prints, Dec 6) | Receipt not printing fixed Dec 5 (1b38fdb). Cathy: ✕ a row, then Print (TEST-PLAN 14.41, 8.8, 8.9) |
| 2 | Rows: horse, name, step, ↗, ✕; click opens the checklist | **Works** | Checklist shows steps, not a to-do list, in Terminal Claude Code (no to-do tool there) |
| 3 | Claude Code status and steps on any desktop | **Works** | |
| 3 | ↗ jumps to the exact Terminal window | **Built** | Dec 6: the hook never sent a tty (hooks have none; it now walks up to the claude process). Mac app selects the tab by tty in Terminal or iTerm. Cathy: send a message in a Claude Code tab, switch tabs, press ↗; allow Automation once |
| 3 | **Allow / Deny** from Derby, with every choice Terminal shows (Always allow, Allow all edits, auto mode) and a plain-English line (Dec 6) | **Works** (all of section 4, Cathy, Dec 6) | Hook was missing from Cathy's settings; fixed Dec 5. Cathy: 4.1 to 4.10 in a **new** Claude Code window, not in auto mode |
| 4 | ChatGPT and Claude in Arc, through the extension | **Built** | Needs the console snippet run in Arc, then section 5 of TEST-PLAN |
| 5 | Claude app: tracked while visible, "can't see" note otherwise | **Built** | Section 6 |
| 6 | Receipt at the bottom of the list; Make a handoff | **Works** | Handoff = .md file with Download (Dec 4). Dec 6: Handoff is only on the receipt, not on the row card |
| 6b | Receipt: where the tokens went (Counted for Claude Code) and Next time tips | **Built** (Dec 6) | Cathy: end a Claude Code chat, check the numbers and tips read right |
| 7 | Bell once on "your turn" | **Works** (Dec 6) | |
| 8 | Backup demo video | **Not built** | Cathy records it Sun Dec 6 |
| 9 | Projects; handoff saved to the project; offered next time | **Dropped for now** (Cathy, Dec 6: "too much") | Not in the demo; the code stays |
| 10 | First-run screen with the extension button | **Built** | Section 10 |
| 11 | Claude app on another desktop | **Works** | Reopen banner once a day (Dec 4) |
| 11 | Grok Bot on another desktop or covered | **Works** (Dec 6) | Its window stops updating, but its chat files keep changing (TESTING 2aa). Derby matches files to bots from Grok Bot's bot list (id and name only), and follows them while Grok Bot is away or covered: working, then your turn after 45 s quiet. Cathy: send a bot a message, cover Grok Bot, wait for yellow |
| 12 | No Node needed (Node inside Derby.app) | **Built** | Try on a Mac without Node (a classmate's) |

## Derby for Mac: shoulds

| Feature | Status | Next |
| --- | --- | --- |
| App icon (design agent's horse) | **Works** | |
| Cloud Claude Code sessions through the relay | **Works** | Seen on Cathy's Mac Dec 4 |
| Codex sessions | **Built** | Not tried with real Codex files: `npm run codex-check` once Codex is used |
| ↗ for app and browser chats | **Built** for the Claude and ChatGPT apps (brings them forward). **Not built** for Grok Bot, and browser chats open the address (maybe a new tab) instead of jumping to the open tab | Mac app: Grok Bot's bundle id; browser: add `#derby-open` to the address (the extension already handles it) |
| Derby's CPU | **Better** (Dec 6) | Was 20 to 25% with chats working. Now about 9% with one working, 2.5% idle. Fixes: Claude app reader stops at non-chat pages and reads idle chats every 3 s; pill redraws 10 a second; sprites pre-shrunk; rows still while the dropdown is closed. Cathy: check the pill gallop doesn't look choppy |

## Derby for iPhone (Thu Dec 10)

| Feature | Status | Next |
| --- | --- | --- |
| SwiftUI app on Cathy's iPhone, pairing through the online relay | **Works** (Dec 9) | Pairs once; the key stays in the Keychain. Wake the relay before a demo (Render's free plan sleeps; unused codes are lost) |
| Home screen: home stretch on top, cards to swipe, swipe up for details (Dec 9) | **Built** | Yellow ring on the number of a horse that's your turn. `-layout list` brings back the lanes |
| Cloud Claude Code sessions show as Claude Code with a cloud icon | **Built** (Dec 9) | |
| App icon (the Mac's horse) | **Built** (Dec 9) | |
| Buzz on "your turn" (ntfy) | **Built** | On since Dec 9. Not tried on the phone yet |
| Receipts on the phone, Live Activities | **Next** | Not for Dec 10 |

## Testing left in TEST-PLAN.md

Done: sections 1 to 4, 7, and 14 and 15 for Terminal (Dec 6). Section 9 dropped. Next: **6 (a chat in the Claude app)**, 8 (ChatGPT and Grok receipts), 5 (Arc), 10. Codex not tested (Cathy rarely uses it).
