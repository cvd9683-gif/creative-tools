#!/usr/bin/env node
/* Claude Code hook for Derby. Claude Code runs this on each event (SessionStart, UserPromptSubmit, PreToolUse,
   PostToolUse, Notification, Stop, StopFailure, SessionEnd) and passes the event as JSON on stdin.
   It forwards the event to the Derby hub on this computer and exits.

   It never prints anything and always exits 0, so it can't change what Claude Code does. If the hub isn't
   running, the event is dropped. Install it with:  node hub/install-claude-code-hooks.mjs */
// Derby's own background run (api/_cli.js) never becomes a lane, asks permission or gets a handoff
if (process.env.DERBY_INTERNAL === "1") process.exit(0);
const PORT = Number(process.env.DERBY_PORT) || 47800;
let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (c) => (input += c));
// Which Terminal tab this is, so Derby's Open can bring that exact tab forward (not just the Terminal app).
// Only on the two events that start or continue a chat, to keep the rest fast.
async function whereAmI(event) {
  if (event !== "SessionStart" && event !== "UserPromptSubmit") return {};
  const out = { derby_term: process.env.TERM_PROGRAM || "" };
  try {
    const { execFileSync } = await import("node:child_process");
    // The hook itself has no terminal ("??"); the claude process a few parents up does. Walk up to it.
    const rows = execFileSync("ps", ["-A", "-o", "pid=,ppid=,tty="], { encoding: "utf8", timeout: 500 });
    const procs = new Map();
    for (const line of rows.split("\n")) {
      const [pid, ppid, tty] = line.trim().split(/\s+/);
      if (pid) procs.set(pid, { ppid, tty });
    }
    let pid = String(process.pid);
    for (let i = 0; i < 8 && procs.has(pid); i++) {
      const { ppid, tty } = procs.get(pid);
      if (/^ttys?\d+$/.test(tty)) { out.derby_tty = "/dev/" + (tty.startsWith("tty") ? tty : "tty" + tty); break; }
      pid = ppid;
    }
  } catch (e) { /* no terminal: leave it out */ }
  return out;
}

process.stdin.on("end", async () => {
  try {
    let body = input || "{}";
    try { const p = JSON.parse(body); body = JSON.stringify(Object.assign(p, await whereAmI(p.hook_event_name))); } catch (e) { /* send as is */ }
    await fetch(`http://127.0.0.1:${PORT}/api/claude-code`, {
      method: "POST", headers: { "content-type": "application/json" }, body, signal: AbortSignal.timeout(1000),
    });
  } catch (e) { /* hub not running: nothing to do */ }
  process.exit(0);
});
