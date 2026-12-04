# Derby relay

Lets Derby for iPhone see the Mac's tracks from anywhere. `server.mjs`: Node, no dependencies, about 200 lines. Tests: `tests/relay.test.js`.

**Not deployed.** Putting it online needs Cathy's OK.

## What it holds

For each chat:
- its name, or "Claude chat 1" with Hide names on
- its service
- its state: working, your_turn, idle or unreadable
- where it lives: terminal, browser or app

Never chat text, prompts, replies, steps, files or permissions. The hub builds the board with `boardOf()` in `hub/relay.mjs`. The relay drops any other field again (`cleanBoard()`). Both are tested.

Keys are kept only as hashes. A pairing code works once, for 10 minutes. Guessing codes is limited to 10 tries per 10 minutes. A Mac room is forgotten after 30 days without updates.

## Try it on the Mac (no deploy)

```bash
npm run relay
```

```bash
npm run phone -- connect http://127.0.0.1:8787
```

```bash
npm run phone -- code
```

Plain `http` is only accepted for this computer. A real relay must use `https`. While testing, the iPhone can reach the Mac's relay on the same Wi-Fi at `http://<Mac's IP>:8787`. For that, iOS needs an App Transport Security exception in the debug build.

## Phone buzz (ntfy)

```bash
npm run phone -- ntfy on
```

It prints a private topic. Subscribe to it in the free ntfy app. On each new "your turn", the hub posts one line, `<name>: your turn`, to `https://ntfy.sh/<topic>`, at most once per chat every 30 seconds. Anyone who knows the topic can read the buzzes, so keep it private. Hide names keeps chat names out of the buzzes too.

## API, for the iPhone app (Mac session)

| Call | Who | Body / answer |
| --- | --- | --- |
| `POST /v1/pair` | phone | `{code}` (spaces and case don't matter) → `{room, phoneKey}`. Save both in the Keychain |
| `GET /v1/rooms/:room/board?since=<at>&wait=25` | phone, `Authorization: Bearer <phoneKey>` | `{lanes: [{id, name, service, state, surface, since}], at}`. Answers at once if the board is newer than `since`, otherwise when it changes or after 25 s. Loop it while the app is open |
| `401` on the board | | the phone was unpaired: show the pairing screen again |

`since` on a lane is when a working chat started its reply (ms), for the horse's position. It's null otherwise.

The Mac side is in the hub. From the Mac app, `GET /api/phone` and `POST /api/phone {action}` with the `x-derby-mac` token. The actions are `connect {url}`, `code`, `unpair`, `disconnect`, `ntfy {on}` and `hideNames {on}`. `npm run phone` does the same from Terminal until the Mac app has a screen for it.

## Online on Render (Cathy OK'd, Dec 4)

`render.yaml` at the repo root sets it up on Render's free plan. Render makes `RELAY_SECRET` once and keeps it, so keys survive restarts. The free plan sleeps after 15 minutes without traffic and takes up to a minute to wake; the hub's cloud long-poll keeps it awake while Derby runs.

1. render.com › sign up with GitHub › allow access to `creative-tools`.
2. New › Blueprint › pick `creative-tools`, branch `claude/vibrant-pasteur-hbap0m` › Apply.
3. When it says Live, open `https://<name>.onrender.com/health`: it should say `{"ok":true,"name":"Derby relay"}`.
4. On the Mac: `npm run phone -- connect https://<name>.onrender.com`.

## Cloud Claude Code sessions

A cloud session's hooks run on Anthropic's computer, which can't reach the hub on the Mac. So `hub/claude-code-cloud-hook.mjs` (registered in the repo's `.claude/settings.json`, runs only when `CLAUDE_CODE_REMOTE=true`) posts each session's folder name, state, step and prompt count to the relay. The hub long-polls `GET /v1/rooms/:room/cloud` and shows each session as a row ("creative-tools · cloud 1"). Never prompts, replies, commands or file names.

Set up once:
1. `npm run phone -- cloud-key` on the Mac. It prints the relay address, the room and a key.
2. In the cloud environment: `DERBY_RELAY_URL` and `DERBY_ROOM` as variables (not secret), and the key as a network secret for the relay's host (the cloud session asks with a secure form; never paste it in chat). The proxy adds it to the hook's requests.
3. New cloud sessions in this repo then show on the Mac. Status only: no Allow / Deny from Derby.

## Hosting (Cathy decides)

Any free Node host works. Options:
- Render free web service (sleeps when idle, about 30 s to wake)
- Fly.io
- Railway trial

Set `RELAY_STORE` to a file path so pairings survive restarts on hosts with a disk. Without it, a restart means pairing again.
