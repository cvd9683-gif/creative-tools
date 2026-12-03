# Derby hub

One lawn for every place you chat with AI. A small program that runs on your own computer and collects chats from:

| Where you chat | How it gets to the hub | Status (Nov 25) |
| --- | --- | --- |
| Claude, ChatGPT, Grok in Chrome | The Derby extension forwards each chat | Works on fake copies of the sites; real sites unchecked |
| Claude Code in the terminal | Claude Code hooks (official) | **Tested with a real Claude Code run**: prompt, steps, reply and session end all arrived |
| Claude / ChatGPT desktop apps | Mac helper, if the Accessibility check passes (`../desktop/`) | Not built |

It only listens on 127.0.0.1, refuses other websites, and saves to `~/.derby/session.json`. Nothing leaves your computer.

## Run it

Needs Node 18 or newer. From `ai-companion/`:

```bash
npm run hub
```

Then open http://127.0.0.1:47800/ (or the extension's side panel, which switches to the hub's lawn when the hub is running).

## Add Claude Code

```bash
node hub/install-claude-code-hooks.mjs
```

That shows what it would add to `~/.claude/settings.json`. Add it with `--write` (keeps a backup), remove it with `--remove`. Start a **new** Claude Code session afterwards. The hooks run in the background and never print anything, so they can't change what Claude Code does; when the hub isn't running they do nothing.

Each Claude Code session gets a row named after its folder, e.g. "poster-site · Terminal":
- you send a prompt → the horse runs, with steps like "Editing files" or "Running a command"
- Claude finishes, or asks for permission → Your turn (and the bell)
- you quit Claude Code → the row sinks and its receipt waits

## Allow / Deny from the Mac app

Running the installer with `--write` also adds a `PermissionRequest` hook (`claude-code-permission.mjs`). When Claude Code needs permission, the chat's lane shows the command or file path (never file contents) with Allow / Deny / Open in Terminal.
- Only the Derby Mac app can answer. It proves itself with a secret the hub writes to `~/.derby/mac-token` (readable only by you). The extension, web pages and the phone can't.
- No answer within about 110 s, "Open in Terminal", or Derby not running: the hook prints nothing, and Claude Code goes on to its usual prompt. **Not yet checked in a real Terminal** (the docs don't say); see TESTING.md.
- Claude's to-do list (TodoWrite) shows on the lane as `todos`.

## Projects

Every chat belongs to a project, saved in `~/.derby/projects.json`. Claude Code chats join the project named after their folder; other chats are asked once, in the handoff editor. A handoff is saved to its project when it's made, and again with your edits when you copy it (the last 20 are kept).

Next time, a lane in that project shows "Last time · Next step" with **Copy last handoff**. Claude Code can start with the last handoff in its context: switch on "Start Claude Code with the project's last handoff" (off by default). It goes in through the `SessionStart` hook (`claude-code-session-start.mjs`), labelled as notes, not instructions.

## Handoffs and prompt swaps

The hub makes these itself by calling Claude with **your own key, saved on your Mac**. Nothing is deployed, and nobody else can use the key: the hub only answers this computer and the Derby extension.

1. Give the hub a way in. Either:
   - **Sign in** (no key to copy): `ant auth login` in Terminal, with a Claude Console account.
   - **Or save a key:** make one at platform.claude.com → API keys, copy it, then from `ai-companion/` run `pbpaste | npm run set-key`. It goes to `~/.derby/anthropic-key`, readable only by you. `npm run set-key -- --remove` deletes it.
2. Set a monthly spend limit in the Console (Settings → Limits) before using it.
3. Restart Derby.

This is billed to the Console account, separately from a Claude subscription. Chat text goes to Claude only when you press "Send this chat" on the consent sheet, and only for that chat. Model: `claude-opus-5-5`. At most two calls run at once.

If there's no key, Derby says so instead of making something up.

## Known gaps

- With the hub running, the extension's toolbar badge and closed-panel bell still only count browser chats.
- If the hub page and the side panel are both open, the bell can ring twice.
- Receipt token estimates for Claude Code only count the prompt and the final reply, not the tool work in between, so they run low. Claude Code's own log records real token counts. Reading it would give real numbers, but its format isn't documented.
- "Open" can't jump to a Terminal window; it says where the chat is.
