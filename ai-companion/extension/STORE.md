# Chrome Web Store: what to paste

The package is `ai-companion/extension/build/derby-extension.zip` (make it again with the command at the end).

## Before you submit

1. Sign in at https://chrome.google.com/webstore/devconsole with your Google account.
2. Pay the one-time developer fee ($5) and fill in your developer name and email.
3. **New item** → upload the zip.

Google reviews it, usually in a few days. Until it's approved, Derby's setup keeps the Load unpacked steps.
After approval, send me the store link and I'll make Derby's setup a single "Add to Chrome" button.

## Store listing

**Name:** Derby

**Summary** (132 characters max):
Shows which of your AI chats is still working and which is waiting on you. Works with the Derby app for Mac.

**Description:**
Derby is a small app for your Mac that shows which AI chat is waiting on you. Each chat gets a lane; the horse runs while the AI answers, and a bell rings once when it's your turn.

This extension lets Derby see your chats in Chrome and Arc on claude.ai, chatgpt.com and grok.com. It needs the Derby app for Mac, from https://derby-site-zeta.vercel.app.

- It only reads. It never types, clicks or sends anything in your chats.
- It talks only to the Derby app on your own Mac. Your chats don't go to any server of ours.
- When you end a chat, Derby prints a receipt for it on your Mac.

**Category:** Productivity · **Language:** English

## Privacy tab

**Single purpose:**
Show the user which of their open AI chats (claude.ai, chatgpt.com, grok.com) is still answering and which is waiting for them, in the Derby app on their own Mac.

**Permission justifications:**

| Permission | Why |
| --- | --- |
| `sidePanel` | Derby's lanes can also show in Chrome's side panel |
| `storage` | Remembers settings, like whether the bell is muted |
| `offscreen` | Plays the bell when a chat finishes, without opening a tab |
| `https://claude.ai/*`, `https://chatgpt.com/*`, `https://grok.com/*` | Reads whether a chat is answering, the chat's name, and your own messages for its receipt |
| `http://127.0.0.1:47800/*` | Sends that to the Derby app on the same Mac. 127.0.0.1 never leaves the computer |

**Remote code:** No, I am not using remote code.

**Data usage:** tick **Website content** and **Personal communications** (it reads AI chats). Then tick all three:
- I do not sell or transfer user data to third parties, outside of the approved use cases
- I do not use or transfer user data for purposes that are unrelated to my item's single purpose
- I do not use or transfer user data to determine creditworthiness or for lending purposes

**Privacy policy URL:** https://derby-site-zeta.vercel.app/site/#privacy

## Images you need

- Icon 128 × 128: `ai-companion/extension/icons/icon-128.png`
- At least one screenshot, 1280 × 800: a screenshot of Derby with a few lanes, on your own screen

## Remaking the zip

```bash
cd ai-companion/extension && rm -rf build && mkdir build && zip -qr build/derby-extension.zip . -x 'build/*' -x '*.DS_Store' -x 'STORE.md'
```
