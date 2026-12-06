#!/usr/bin/env node
/* Claude Code hook for cloud sessions. Reports this session's state to Cathy's Derby relay, so Derby on her Mac shows
   it like a Terminal chat. Runs only in cloud sessions (CLAUDE_CODE_REMOTE=true); anywhere else it exits at once.

   Sends: the folder's name, the state (working / your turn), the current step ("Running a command") and how many
   prompts so far (a number). Never prompts, replies, file names, commands or anything else from the chat.

   Settings (the cloud environment's variables, not secret): DERBY_RELAY_URL, DERBY_ROOM.
   The key: saved as a network secret for the relay's host, so the environment's proxy adds it; nothing here holds it
   (DERBY_CLOUD_KEY works too, for a local test). It never prints anything and always exits 0.
   Node's fetch skips the environment's proxy unless NODE_USE_ENV_PROXY=1, and then the key is never added (Cathy, Dec 6:
   this chat had no row; the relay said 401). .claude/settings.json runs the hook with it. */
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { stepFor } from "./steps.mjs";

if (process.env.CLAUDE_CODE_REMOTE !== "true" && process.env.DERBY_CLOUD_TEST !== "1") process.exit(0);
const RELAY = (process.env.DERBY_RELAY_URL || "").replace(/\/$/, "");
const ROOM = process.env.DERBY_ROOM || "";
const WAIT = Number(process.env.DERBY_CLOUD_TIMEOUT_MS) || 1500; // a test on a busy machine can give it longer
if (!/^https:\/\//.test(RELAY) && !/^http:\/\/127\.0\.0\.1(:|$)/.test(RELAY) || !/^[A-Za-z0-9_-]{8,40}$/.test(ROOM)) process.exit(0);

let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (c) => (input += c));
process.stdin.on("end", async () => {
  try {
    const p = JSON.parse(input || "{}");
    const id = String(p.session_id || "").replace(/[^A-Za-z0-9_-]/g, "").slice(0, 80);
    if (!id) return;
    const memo = path.join(os.tmpdir(), "derby-cloud-" + id + ".json");
    let m = {}; try { m = JSON.parse(fs.readFileSync(memo, "utf8")); } catch {}
    const name = p.cwd ? path.basename(p.cwd) : "Cloud session";
    let state = null, step = null;
    switch (p.hook_event_name) {
      case "UserPromptSubmit": m.prompts = (m.prompts || 0) + 1; state = "working"; break;
      case "PreToolUse": state = "working"; step = stepFor(p.tool_name); break;
      case "Stop": case "StopFailure": case "Notification": state = "your_turn"; break;
      case "SessionEnd": break;
      default: return;
    }
    if (!m.prompts && p.hook_event_name !== "SessionEnd") return; // a row only once a message was sent
    fs.writeFileSync(memo, JSON.stringify(m));
    const url = RELAY + "/v1/rooms/" + ROOM + "/cloud/" + id;
    const headers = { "content-type": "application/json", authorization: "Bearer " + (process.env.DERBY_CLOUD_KEY || "added-by-the-proxy") };
    if (p.hook_event_name === "SessionEnd") await fetch(url, { method: "DELETE", headers, signal: AbortSignal.timeout(WAIT) });
    else await fetch(url, { method: "PUT", headers, body: JSON.stringify({ name, state, step, prompts: m.prompts }), signal: AbortSignal.timeout(WAIT) });
  } catch (e) { /* relay asleep or unreachable: skip this one */ }
  finally { process.exit(0); }
});
