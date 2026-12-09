#!/usr/bin/env node
/* Shows what Derby can read from your Codex sessions, without any chat text: how many session files changed in the
   last day, and how many turn starts, turn ends, permission asks and messages it recognised in them.
   Run:  npm run codex-check */
import { createCodexWatcher } from "./codex.mjs";
const count = {}, files = new Set(), types = {};
const w = createCodexWatcher({ onEvent: (id, ev, file) => { files.add(file); count[ev.kind] = (count[ev.kind] || 0) + 1; } });
const n = w.poll();
console.log("Codex sessions folder:", w.root);
if (!n) {
  console.log("Nothing recognised. If you use Codex, send it one message and run this again; if still nothing, paste this output to the cloud session.");
} else {
  console.log("Session files from the last day:", files.size);
  console.log("Recognised:", Object.entries(count).map(([k, v]) => k + " " + v).join(", "));
  console.log(count.start && count.end ? "Looks right: Derby can tell when a Codex turn starts and ends." : "Turn starts or ends are missing. Paste this output to the cloud session.");
}
