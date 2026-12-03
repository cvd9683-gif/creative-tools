# Derby for Mac: full test pass

One pass through every must on `SCOPE.md`. For each test, write **Pass**, **Fail** or **Odd** plus one line on what you saw. Skip design opinions for now; those come in the critique round after this.

Takes about 45 minutes. Use real chats only.

---

## 0. Setup (once)

1. Quit Derby (right-click the pill → Quit Derby).
2. Get the newest build:
   ```bash
   cd ~/creative-tools && git pull origin claude/vibrant-pasteur-hbap0m && bash ai-companion/desktop/Derby/build.sh && open ai-companion/desktop/Derby/build/Derby.app
   ```
3. Connect Claude Code (adds the status, permission and handoff hooks):
   ```bash
   cd ~/creative-tools/ai-companion && node hub/install-claude-code-hooks.mjs --write
   ```
4. Claude API for receipts and handoffs. Pick one:
   - `ant auth login` (browser sign-in, no key to copy), or
   - make a key at platform.claude.com → API keys, copy it, then `cd ~/creative-tools/ai-companion && pbpaste | npm run set-key`.

   Set a monthly spend limit in the Console first.
5. Arc: open `arc://extensions`, find Derby, press the reload arrow. Then reload any open ChatGPT and claude.ai tabs.
6. Open **two new Terminal windows**, both in `~/creative-tools`, and run `claude` in each. Old sessions don't have the new hooks.

---

## 1. The pill (must 1)

| # | Do | Expect |
| --- | --- | --- |
| 1.1 | Look at the screen before sending anything | Pill in its corner, no dots yet |
| 1.2 | Drag the pill somewhere else, quit and reopen Derby | It comes back where you left it |
| 1.3 | Right-click the pill | Open Derby, Settings, Quit Derby |
| 1.4 | Click the pill, press ⌘Q | Derby quits, Terminal stays open |
| 1.5 | Click the pill, press Esc, type in Terminal | List closes, your typing goes to Terminal |
| 1.6 | Run the `open` line twice | Only one pill |

## 2. Claude Code lanes (must 2, 3, 7)

Send these in **Terminal 1**.

| # | Prompt | Expect |
| --- | --- | --- |
| 2.1 | `Read the files in this folder and tell me in two sentences what this project is.` | A dot appears and glides. Click the pill: a lane named after the folder, a step like "Reading files". Then it turns **Your turn**, the dot goes yellow, the **bell rings once** |
| 2.2 | `Make a 3-step plan first. Then do it: 1) list the files in ai-companion/hub 2) count them 3) tell me the count.` | Click the lane: a checklist with 3 steps that tick off one by one |
| 2.3 | `Before doing anything else, ask me a multiple choice question: do I prefer red or blue? Wait for my answer.` | Your turn while it waits. Answer in Terminal |
| 2.4 | `Say hi in five words.` | Quick run, then Your turn. Bell rings once, not twice |
| 2.5 | Click the **↗** on the lane | Terminal comes to the front |

## 3. Allow / Deny (must 3)

Send in **Terminal 2**. Between tries, drag `derby-test.txt` from your Desktop to the Trash yourself.

| # | Prompt | Do | Expect |
| --- | --- | --- | --- |
| 3.1 | `Run this exact command: touch ~/Desktop/derby-test.txt` | Keep typing in Terminal 1 while it arrives | The lane opens by itself with a yellow border, shows `touch ~/Desktop/derby-test.txt` and Allow / Deny / Open in Terminal. Your typing isn't interrupted |
| 3.2 | same | Press **Allow** | The file appears on your Desktop. Terminal never asked |
| 3.3 | same | Press **Deny** | No file. Claude says it was denied from Derby |
| 3.4 | same | Press **Open in Terminal** | Terminal asks you the usual question |
| 3.5 | same | Do nothing for 2 minutes | Terminal asks you the usual question; the lane stops asking |

## 4. Browser chats in Arc (must 4)

| # | Where | Prompt | Expect |
| --- | --- | --- | --- |
| 4.1 | chatgpt.com, new chat | `Write a 200-word story about a horse race at a county fair. Don't use any tools.` | A ChatGPT lane (purple dot) appears, glides while it writes, Your turn and bell when done |
| 4.2 | claude.ai, new chat | `Write a short story about a carnival horse race, then a haiku about it.` | A Claude lane appears and does the same |
| 4.3 | Move Arc to another desktop, send `Say hi in five words.` in ChatGPT | | The lane still updates |
| 4.4 | Close the ChatGPT tab | | The lane stays, **no receipt pops up** |

## 5. Claude app (must 5)

Turn on: menu bar flag → **Follow the Claude app**. Allow Accessibility when macOS asks.

| # | Do | Expect |
| --- | --- | --- |
| 5.1 | In the Claude app, new chat: `Write a 150-word story about a horse race.` | A lane appears and goes to Your turn when done |
| 5.2 | Move the Claude app to another desktop | The lane says it can't see this chat right now, and suggests opening it in the browser |

## 6. Receipt and handoff (must 6, 9)

Use the Terminal 1 lane from section 2.

| # | Do | Expect |
| --- | --- | --- |
| 6.1 | Press **✕** on the lane | A receipt from the real chat: your words vs Claude's, with ≈ Estimate tags |
| 6.2 | Press **Find shorter prompts** | A consent sheet first. After you agree, a prompt swap made from your real prompts |
| 6.3 | Press **Make a handoff** | Consent, then a handoff in six parts from the real chat, a project picker set to `creative-tools` |
| 6.4 | Press Copy, paste into Notes | The six parts paste cleanly |
| 6.5 | Right-click pill → Settings → turn on "Start Claude Code with the project's last handoff". Start a new `claude` in `~/creative-tools`, ask `What do you know about where we left off?` | Claude mentions the handoff you just saved |
| 6.6 | Start a ChatGPT chat, open its lane | It asks which project once. Pick creative-tools. "Last time" and **Copy last handoff** show |

## 7. Rows and receipts rules (must 1)

| # | Do | Expect |
| --- | --- | --- |
| 7.1 | Quit `claude` in Terminal 2 (`/exit`) | Lane stays, no receipt |
| 7.2 | Next morning after 4 am | Yesterday's lanes are gone, nothing printed |

## 8. First run and no Node (must 10, 11)

Best on a second macOS user account (System Settings → Users & Groups → Add User), or a classmate's Mac on Sat.

| # | Do | Expect |
| --- | --- | --- |
| 8.1 | Copy `Derby.app` there, right-click → Open | It opens without installing Node |
| 8.2 | First launch | "Want web chats too?" screen with clear steps for any Chromium browser |

## 9. Backup (must 8)

| # | Do |
| --- | --- |
| 9.1 | Screen-record sections 2, 3 and 6 working (⌘⇧5) |
| 9.2 | Open the web demo and check the "made-up data" banner shows |

---

## Known not done yet

- **Calmer receipt:** the receipt still has the long layout. The cloud session is building the one-bar version.
- **One look:** waiting on your pick (carnival, calm black or mix).
- **App icon:** a should.
- **iPhone:** after the Mac passes.
