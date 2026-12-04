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

Free, with no key to set up (Cathy, Dec 4). Derby picks the first of these that works (`api/_lib.js`, `writer()`):

1. **The person's own Claude Code** (`api/_cli.js`). If `claude` is installed, the hub runs `claude -p` once per request: no tools, no MCP, not saved as a session, in an empty temporary folder, on the Claude plan they're signed in with. The chat goes in through stdin. `DERBY_INTERNAL=1` makes Derby's own hooks skip that run, so it never becomes a lane. Set `DERBY_CLAUDE` to a path to use a different `claude`, or to an empty string to turn this off.
2. **An API key, if someone saved one** (optional): `pbpaste | npm run set-key` from `ai-companion/`, or `ANTHROPIC_API_KEY`. A key wins over Claude Code when both exist. Billed to that Console account.
3. **Neither:** Make a handoff and Find shorter prompts copy a request instead ("Let Claude write the handoff"). The person pastes it into the same chat, and that AI writes it with the whole chat in front of it. Nothing leaves the Mac through Derby. `GET /api/writer` tells the page which case it's in.

In cases 1 and 2, chat text goes to Claude only after "Send this chat" on the consent sheet, and only for that chat. At most two run at once. If a call fails, Derby says so instead of making something up.

## Known gaps

- With the hub running, the extension's toolbar badge and closed-panel bell still only count browser chats.
- If the hub page and the side panel are both open, the bell can ring twice.
- Receipt token estimates for Claude Code only count the prompt and the final reply, not the tool work in between, so they run low. Claude Code's own log records real token counts. Reading it would give real numbers, but its format isn't documented.
- "Open" can't jump to a Terminal window; it says where the chat is.
