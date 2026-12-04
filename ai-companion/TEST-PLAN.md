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
| 2.5 | Quit `claude` in Terminal 2 (`/exit`) | Row goes, **no receipt pops up**. Window shows "1 chat closed. Its receipt is ready when you end the session" with End session. Pill shows a ticket badge |

## 3. Claude Code lanes

Send in **Terminal 1**.

| # | Prompt | Expect |
| --- | --- | --- |
| 3.1 | `Read the files in this folder and tell me in two sentences what this project is.` | Row named after the folder, step like "Reading files", then your turn with one bell |
| 3.2 | `Make a 3-step plan first. Then do it: 1) list the files in ai-companion/hub 2) count them 3) tell me the count.` | The row's checklist shows 3 steps that tick off one by one |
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
| 6.2 | Press **Later** | The line goes and doesn't come back until Derby restarts |
| 6.3 | Restart Derby, start a reply in Claude | Reopen now is hidden while the reply runs, back when it ends |
| 6.4 | Press **Reopen now** | Claude quits normally and comes back, the line goes |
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
| 8.1 | Press ✕ | Receipt: one bar (you vs Claude), one sentence, Try next time, Make a handoff, Details folded |
| 8.2 | Open **Details** | Token lines with ≈, rating buttons, the fine print |
| 8.3 | Press **Find shorter prompts** | Consent first. After you agree: one prompt to try with Copy prompt, made by your own Claude Code. "What you wrote" folded underneath |
| 8.4 | Press **Copy prompt**, paste in Notes | Just the new prompt |
| 8.5 | Press **Make a handoff** | Consent, then six parts from the real chat, project set to `creative-tools` |
| 8.6 | Copy, paste into Notes | Six parts paste cleanly |
| 8.7 | End two more rows quickly | "Next receipt" appears instead of Done; the receipts come one after another |
| 8.8 | Press **End session** on the closed-chats note from 2.5 | Every waiting receipt prints, one after another |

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
| 10.2 | Next morning after 4 am | Yesterday's rows are gone quietly, nothing prints |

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

---

## Known not done yet

- **Real gallop:** the design agent is drawing stride frames. Web lanes rock as a stand-in; the Mac lanes glide.
- **Grok Bot off-desktop:** shows "can't see". The read-only file experiment comes after the Grok test.
- **Dark dropdown and closed-chats badge:** with the Mac session.
- **iPhone app:** after Tuesday.
