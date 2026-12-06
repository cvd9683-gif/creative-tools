# Derby for Mac: full test pass (Dec 4 version)

Every case on `SCOPE.md`, including every Allow / Deny situation. For each row write **Pass**, **Fail** or **Odd** plus one line on what you saw. Design opinions go in the critique round, not here.

Takes about 75 minutes. Use real chats only. Do the sections in order: later ones use chats from earlier ones.

---

## 0. Setup (once)

1. Get the newest build. It quits Derby, installs it to `/Applications` and opens it:
   ```bash
   cd ~/creative-tools && git pull origin claude/vibrant-pasteur-hbap0m && bash ai-companion/desktop/Derby/build.sh
   ```
2. Connect Claude Code (status, permission and handoff hooks):
   ```bash
   cd ~/creative-tools/ai-companion && node hub/install-claude-code-hooks.mjs --write
   ```
3. Arc: open `arc://extensions`, find Derby, press the reload arrow. Reload any open ChatGPT and claude.ai tabs.
4. Right-click the pill › Settings › Set up Derby: Claude Code, Claude app and Grok app all on. Accessibility should already be allowed.
5. Open **two new Terminal windows** in `~/creative-tools` and run `claude` in each (old sessions don't have the new hooks).
6. Check the icon in the Dock or Finder is the deep green one.

---

## 1. The pill (option E)

| # | Do | Expect |
| --- | --- | --- |
| 1.1 | Look before sending anything | Black pill, dimmed, horse standing, faint rim |
| 1.2 | Send a message in Terminal 1 | A red streak starts on the rim within 2 s and creeps round; the horse gallops |
| 1.3 | Wait for the reply to finish | The streak jumps to the top right, glows yellow, one pulse ring, **one** bell. Horse stops if nothing else works |
| 1.4 | Drag the pill, quit Derby, open it from Applications | It comes back where you left it |
| 1.5 | Right-click the pill | Open Derby, Settings, Quit Derby, Follow items with ticks |
| 1.6 | Click the pill, press ⌘Q | Derby quits, Terminal stays open |
| 1.7 | Click the pill, press Esc, type in Terminal | Dropdown closes, typing goes to Terminal |
| 1.8 | Open Derby from Spotlight while it runs | Still one pill |
| 1.9 | Get 5+ chats going (Terminals, browser, apps) | 4 streaks plus "+N". A chat that just started working always gets a streak |
| 1.10 | System Settings › Accessibility › Display › Reduce Motion on | Horse stands still, streaks jump instead of creeping, no pulse ring. Turn it off after |

## 2. Dropdown and Derby window

| # | Do | Expect |
| --- | --- | --- |
| 2.1 | Click the pill | Dark dropdown, one row per chat, rider in its silk, chat name, current step |
| 2.2 | Click a Claude Code row | It opens to Claude's checklist |
| 2.3 | Press ↗ on a Terminal row | Terminal comes to the front |
| 2.4 | Open full Derby (right-click › Open Derby) | Dark window that matches the dropdown: same green, same riders |
| 2.5 | Quit `claude` in Terminal 2 (`/exit`) | Row goes, **no receipt pops up**. One note shows "Receipt ready" with its name and **Print**. Pill shows a ticket badge. Running chats are untouched |
| 2.6 | Look at the riders in the dropdown while a chat works | Legs move through the gallop, three white streaks behind, lanes not in step |

## 3. Claude Code lanes

Send in **Terminal 1**.

| # | Prompt | Expect |
| --- | --- | --- |
| 3.1 | `Read the files in this folder and tell me in two sentences what this project is.` | Row named after your message ("Read the files in this folder…"), step like "Reading files", then your turn with one bell |
| 3.2 | `Use your todo list tool for this. Make a todo list with 3 items, then do them one at a time, marking each done as you go: 1) list the files in ai-companion/hub 2) count them 3) tell me the count.` | The row's checklist shows 3 steps that tick off one by one |
| 3.3 | `Before doing anything else, ask me a multiple choice question: red or blue? Wait for my answer.` | Your turn while it waits. Answer in Terminal: back to working |
| 3.4 | `Say hi in five words.` | Quick run, then your turn. Bell once, not twice |

## 4. Allow / Deny (every case)

Use a fresh `claude` in **Terminal 2**. Between tries, drag `~/Desktop/derby-test.txt` to the Trash yourself.

| # | Prompt / setup | Do | Expect |
| --- | --- | --- | --- |
| 4.1 | `Run this exact command: touch ~/Desktop/derby-test.txt` | Keep typing in Terminal 1 while it arrives | Row opens by itself with a yellow edge, shows the command and **Allow / Deny / Open in Terminal**. Your typing isn't interrupted |
| 4.2 | same | **Allow** | File appears on the Desktop. Terminal never asked. Row goes back to working, then your turn |
| 4.3 | same | **Deny** | No file. Claude says it was denied and carries on without it |
| 4.4 | same | **Open in Terminal** | Terminal asks the usual question. Answer there: Derby's buttons go away |
| 4.5 | same | Do nothing for 2 minutes | Terminal asks the usual question; Derby's buttons go away |
| 4.6 | same | Answer **in Terminal** first, then press Allow in Derby | Derby's buttons are already gone, or pressing does nothing. Nothing runs twice |
| 4.7 | Two permission prompts at once: send 4.1 in Terminal 2 and `Run this exact command: touch ~/Desktop/derby-test-2.txt` in Terminal 1 | Allow one, Deny the other | Each row shows its own command. Only the allowed file appears |
| 4.8 | A file edit: `Create a file ~/Desktop/derby-note.txt containing the word hi` | Allow | Row shows the file path (never the contents). File appears |
| 4.9 | same as 4.1 | Quit Derby while the buttons show | Terminal asks the usual question within a few seconds. Nothing hangs |
| 4.10 | same as 4.1 | Move Terminal to another desktop first | The pill still turns yellow and the buttons still work from this desktop |

## 5. Browser chats (Arc)

| # | Where | Do | Expect |
| --- | --- | --- | --- |
| 5.1 | chatgpt.com, new chat | `Write a 200-word story about a horse race at a county fair. Don't use any tools.` | ChatGPT row (blue hoops), working, then your turn and bell |
| 5.2 | claude.ai, new chat | `Write a short story about a carnival horse race, then a haiku about it.` | Claude row does the same |
| 5.3 | Move Arc to another desktop, send `Say hi in five words.` in ChatGPT | | The row still updates |
| 5.4 | Close the ChatGPT tab | | Row goes, no receipt pops up, the closed-chats note counts it |

## 6. Claude app

| # | Do | Expect |
| --- | --- | --- |
| 6.1 | Quit the Claude app, open it from the Dock | Within 2 s the dropdown says Derby needs to reopen it once, with **Reopen now** and **Later** |
| 6.2 | While the line shows, start a reply in Claude | Reopen now is hidden while the reply runs, back when it ends |
| 6.3 | Press **Later**, then quit and reopen Derby | The line goes and stays gone until 4 am, even after the restart |
| 6.4 | To see the line again today: quit Derby, run `defaults delete app.derby.mac relaunchQuietUntil`, open Derby. Press **Reopen now** | The line is back. Claude quits normally and comes back, the line goes |
| 6.5 | New chat: `Write a 150-word story about a horse race.` | Row appears, working, then your turn with one bell |
| 6.6 | Start another reply, move Claude to another desktop until it ends | Row goes to your turn with one bell, while you're still away |

## 7. Grok Bot

Grok Bot on this desktop unless the row says otherwise.

| # | Do | Expect |
| --- | --- | --- |
| 7.1 | Look at the pill before messaging any bot | Idle bots don't add rows |
| 7.2 | Send a bot a message | Light streak on the rim within 2 s, Grok row (black diamonds) working |
| 7.3 | While it works, switch to a **different** bot | When it finishes: your turn, yellow, one bell |
| 7.4 | Open the bot that finished | Your turn clears |
| 7.5 | Send a message and stay on that bot until it finishes | No yellow, no bell (you were looking at it) |
| 7.6 | Send a message, move Grok Bot to another desktop | Row says "can't see this chat right now". Back on this desktop it catches up |

## 8. Receipt and handoff

End the Terminal 1 row with ✕.

| # | Do | Expect |
| --- | --- | --- |
| 8.1 | Press ✕ | The receipt slides out at the bottom of the list, under the rows; the lawn and rows stay in view above it. One bar (you vs Claude), one sentence, Try next time, Make a handoff, Details folded. No "< Lanes" |
| 8.2 | Open **Details** | Token lines with ≈, rating buttons, the fine print |
| 8.3 | Press **Find shorter prompts** | Consent first. After you agree: one prompt to try with Copy prompt, made by your own Claude Code. "What you wrote" folded underneath |
| 8.4 | Press **Copy prompt**, paste in Notes | Just the new prompt |
| 8.5 | Press **Make a handoff** | Consent, then six parts from the real chat, project set to `creative-tools` |
| 8.6 | Copy, paste into Notes | Six parts paste cleanly |
| 8.7 | End two more rows quickly | "Next receipt" appears instead of Done; after it, the next receipt prints in the same spot |
| 8.8 | Press **Print** on the receipts-ready note | Every ready receipt prints, one after another (closed chats and ones you ended). Rows still running stay |
| 8.9 | With 2 receipts ready, press Print, look at the first, then close the dropdown (click the pill or press Esc) without Done | The note still shows both. Press Print, then Done on each: they're gone, and the note goes |

## 9. Projects and handoffs that carry over

| # | Do | Expect |
| --- | --- | --- |
| 9.1 | Right-click › Settings: turn on "Start Claude Code with the project's last handoff" | Saved |
| 9.2 | New `claude` in `~/creative-tools`: `What do you know about where we left off?` | Claude mentions the handoff from 8.5 |
| 9.3 | Start a ChatGPT chat, open its row | Asks which project once. Pick creative-tools. "Last time" and **Copy last handoff** show |

## 10. Bell and day rules

| # | Do | Expect |
| --- | --- | --- |
| 10.1 | Mute with the bell button, finish a reply | No bell. Unmute: next one rings |
| 10.2 | Next morning after 4 am | Rows of chats you closed yesterday are gone quietly, nothing prints. A chat you left open still has its row |

## 11. New user (second macOS account, or a classmate's Mac on Sat)

| # | Do | Expect |
| --- | --- | --- |
| 11.1 | Copy `Derby.app` there, double-click | macOS blocks it. System Settings › Privacy & Security › **Open Anyway** opens it. Screenshot this for the site |
| 11.2 | First launch | "Want web chats too?" with steps for any Chromium browser, then Set up Derby, then the pill hint |
| 11.3 | Turn on the Claude app in Set up Derby | macOS asks for Accessibility once |
| 11.4 | Run it without Node installed | Everything works (Derby carries its own) |

## 12. Phone link (optional before Tuesday)

| # | Do | Expect |
| --- | --- | --- |
| 12.1 | `cd ~/creative-tools/ai-companion && npm run relay` in a spare Terminal, then `npm run phone -- connect http://127.0.0.1:8787` | "Connected" |
| 12.2 | `npm run phone -- ntfy on`, subscribe to the topic in the ntfy app | Next your turn buzzes the phone once with "<chat>: your turn" |
| 12.3 | `npm run phone -- hide-names on` | The buzz says "Claude chat 1" instead of the name |

## 13. Backup

| # | Do |
| --- | --- |
| 13.1 | Screen-record sections 3, 4 and 8 working (⌘⇧5) |
| 13.2 | Open the web demo and check the "made-up data" banner shows |

## 14. Past bugs: check they stay fixed

Every bug found so far, so you can see each one is really gone. Some overlap with rows above; those point back. Mark **Pass** if the old problem doesn't happen.

### Keyboard and copies

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.1 | ⌘Q quit the front app instead of Derby | Same as 1.6 | Derby quits, Terminal stays |
| 14.2 | A permission row opening by itself took the keyboard | Same as 4.1 | Your typing in Terminal isn't interrupted, ⌘Q doesn't quit Derby |
| 14.3 | Two Derby copies, or two pills | Same as 1.8. Then Finder › Go › Applications, search "Derby" in Spotlight | One pill. Only one Derby.app, in /Applications |
| 14.4 | The old pill came back after a rebuild | After setup step 1 | The new rim pill shows, not the old dot |

### Accessibility

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.5 | Accessibility was lost on every rebuild, and re-adding didn't save | Run `build.sh` twice, then send a Grok Bot message | Grok row still appears. macOS didn't ask again |
| 14.6 | A grant given while Derby ran did nothing until a restart | Settings › Privacy › Accessibility: turn Derby off, then on, while Derby runs. Send a Grok Bot message | Grok row appears within a few seconds, no restart |
| 14.7 | Grok Bot was looked for under the wrong app id | Same as 7.2 | Grok row appears |

### Pill

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.8 | The pill grew off the right edge of the screen | Drag the pill to the far right edge, start 3 chats | Pill stays fully on screen |
| 14.9 | The horse stood still while chats were running | Start a reply | Horse gallops while anything works |
| 14.10 | A new working chat was hidden when 4 tracks were full | Same as 1.9 | The newest working chat always has a streak |
| 14.11 | Grok showed in its own separate pill | Run a Grok Bot and a Terminal chat at once | One pill, both on the same rim |

### Start-up

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.12 | A broken Node on the Mac stopped the hub starting | Quit Derby, open it again | Rows show up. Nothing about Node |
| 14.13 | No onboarding for someone who'd seen it before | Same as 11.2 | Onboarding shows on a new account |
| 14.14 | Derby asked for an API key | Look through Set up Derby and Settings | No key field anywhere |

### Receipts

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.15 | A receipt popped up when a tab closed | Same as 5.4 | No pop-up |
| 14.16 | A closed Terminal's receipt was held with no sign | Same as 2.5 | The receipts-ready note shows, with Print |
| 14.29 | Two notes at once, and End session ended every running chat | Have one chat you ended and one that closed by itself | One note, "2 receipts ready". Print leaves running chats alone |
| 14.30 | A receipt left open behind a closed window blocked Print | Same as 8.9 | Print works |
| 14.31 | build.sh said "Derby didn't quit" (Dec 4: its check also matched the iPhone Derby in the Simulator) | With a receipt showing in the dropdown, run build.sh | Derby quits and the new build opens. The receipt is back in the "receipts ready" note |
| 14.32 | A chat that came back (porty) still showed as a receipt ready, and old receipts piled up | End a Grok bot's row, then send it a message again. Then press **Clear** on the note | The bot leaves the note while it runs again. Clear empties the note without printing |
| 14.33 | The checklist stayed empty with Claude Code 2.1 (its to-do tool is now TaskCreate / TaskUpdate), and a step said "ToolSearch" | Same as 3.2 | Steps tick off; no step shows an internal tool name |
| 14.34 | Every Terminal row was called "creative-tools" | Two Terminals in the same folder | Each row is named after its first message |
| 14.35 | Print made you go through receipts you'd already looked at | Same as 8.9 | A receipt goes only when you press Done, and never prints again after that |
| 14.36 | A cloud row said Idle and offered Open and Handoff | Start a cloud session in the creative-tools environment and send it a message | Row "creative-tools · cloud 1" works, then shows Your turn. Its card says it's a cloud session, with no Open or Handoff |
| 14.37 | The receipt took two clicks: the first only focused the dropdown | Same as 8.1, press **Done** once | One click is enough, on Done, Next receipt and Make a handoff |
| 14.38 | The Reopen line came back after every Derby restart | Same as 6.3 | Once a day at most; Later lasts until 4 am |
| 14.39 | Make a handoff showed a "Send this chat" screen, with no file to take to the next AI | In a Claude Code chat that edited a file, press **Handoff** | The handoff shows right away, no send screen: the first message as the goal, Claude's replies, the files it changed, the checklist. Nothing is saved yet. Press **Download**: the .md file is in Downloads and the button becomes **Show in Finder**. Then press **Close** (or Esc): in the Mac app you're back on the list in one click, no second lawn and no "< Lanes"; a receipt that was showing is still in its slot |
| 14.40 | Switching between the receipt and the handoff blinked: an empty "< Lanes" frame, and going back replayed the receipt's print (Dec 4 5:57 PM recording) | With a receipt showing, press **Make a handoff**, then **Close** | The receipt stays until the handoff is drawn, then the handoff replaces it in one step. Back on the list, the receipt is there whole, without printing again |
| 14.41 | ✕ printed no receipt on a busy Mac (Dec 4 8:07 PM: the receipt's page was suspended before it drew, because it waited outside the window) | With the Mac busy (or after a minute with the dropdown open and no receipt), press ✕ on a row | The receipt prints under the rows within a few seconds |
| 14.17 | An old receipt from a past day (Nov 25) showed | Same as 10.2 | Nothing from earlier days prints |
| 14.18 | "No estimate" showed next to an Estimate tag | Same as 8.3 | The tag and "No estimate" never show together |
| 14.19 | "undefined sent this session" | Open any receipt's Details | Every line has a real name or number |

### Signals

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.20 | The bell rang twice | Same as 3.4 | One bell |
| 14.21 | In the Claude app, Stop blinking during a reply counted as a new message | Same as 6.5 | One working stretch, one your turn |
| 14.22 | The Claude app froze when on another desktop | Same as 6.6 | Your turn arrives while you're away |
| 14.23 | Arc's history menu was read as chat messages | Open Arc's history menu, then look at the pill | No new row |

### Look

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.24 | The Your turn flag covered the horse in the lane above | Get two chats on your turn at once, open full Derby | Each flag stays in its own lane |
| 14.25 | Night silks were salmon and lavender | Open full Derby | Claude red, ChatGPT blue, Grok light, Gemini yellow |
| 14.26 | The full window had a navy sky and looked different from the dropdown | Same as 2.4 | Same dark green in both |

### Hub

| # | What broke before | Do | Expect now |
| --- | --- | --- | --- |
| 14.27 | The checklist and permission parts only worked with test data | Same as 3.2 and 4.1 | Both come from real Claude Code chats |
| 14.28 | Make a handoff opened Derby but ignored which chat | Same as 8.5 | The handoff is for the chat you ended |

Still a known limit, not a bug to fix by Tuesday: **Grok Bot on another desktop shows "can't see"** (7.6).

## 15. New: Open goes to the right place, Codex, apps on other desktops

| # | Do | Expect |
| --- | --- | --- |
| 15.1 | Two Terminal windows each running `claude`. Press ↗ on the **second** one's row | That exact window and tab comes forward, not just Terminal |
| 15.2 | A ChatGPT chat open in Arc, another tab in front. Press ↗ on its row | Arc goes to that chat's tab. No extra tab is left open |
| 15.3 | Close that ChatGPT tab, press ↗ on its row again | It opens in a new tab |
| 15.4 | Press ↗ on a Grok Bot row | Grok Bot comes forward |
| 15.5 | If you use Codex: `npm run codex-check` in `~/creative-tools/ai-companion` | "Looks right" (or paste what it says) |
| 15.6 | Codex: send `Say hi in five words.` | A Codex row (pink silks) works, then your turn with one bell |
| 15.7 | Grok Bot and the Claude app on another desktop, a reply finishing there | See the desktop experiment in the note to the Mac session. Write what the pill did |

---

## Known not done yet

- **Checklist in Terminal Claude Code:** Cathy's Terminal Claude Code has no to-do tool turned on (it said so, Dec 4), so it plans in plain text and Derby shows the steps instead. The checklist works with the Claude app's Claude Code (its plan tool). 3.2 counts as Odd, not Fail.
- **↗ to the exact Terminal window and Clear on the Mac note:** notes given to the Mac session, not built yet.

- **Grok Bot off-desktop:** shows "can't see". The file watcher (recording until about 23:55 on Dec 4) uses your Grok run in section 7 to see if the files show the change.
- **Set up Derby and first-run panels are dark now too.** Say if they should stay light.
- **iPhone app:** after Tuesday.
