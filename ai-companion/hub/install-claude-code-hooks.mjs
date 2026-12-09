/* Adds Derby's hook to Claude Code's user settings (~/.claude/settings.json), so every Claude Code session
   shows up in Derby. Run from ai-companion/:
       node hub/install-claude-code-hooks.mjs            shows what it would add, changes nothing
       node hub/install-claude-code-hooks.mjs --write    adds it (keeps a backup next to the file)
       node hub/install-claude-code-hooks.mjs --remove   takes Derby's hooks out again
   The tracking hooks run in the background ("async"), so they never slow Claude Code down.
   One more, PermissionRequest, waits (up to 2 minutes) so you can Allow or Deny from the Derby Mac app. If Derby
   doesn't answer, or isn't running, Claude Code asks in Terminal as usual.
   And a SessionStart hook that gives Claude the project's last handoff, only once you switch that on in Derby.
   The hooks run with the Node that runs this installer (the one packed inside Derby.app when the app installs them). */
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const EVENTS = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Notification", "Stop", "StopFailure", "SessionEnd"];
const hookFile = path.join(path.dirname(fileURLToPath(import.meta.url)), "claude-code-hook.mjs");
const command = `"${process.execPath}" "${hookFile}"`;
const permFile = path.join(path.dirname(hookFile), "claude-code-permission.mjs");
const permHook = { type: "command", command: `"${process.execPath}" "${permFile}"`, timeout: 120 };
const startFile = path.join(path.dirname(hookFile), "claude-code-session-start.mjs");
const startHook = { type: "command", command: `"${process.execPath}" "${startFile}"`, timeout: 10 };
const file = path.join(os.homedir(), ".claude", "settings.json");
const mode = process.argv.includes("--write") ? "write" : process.argv.includes("--remove") ? "remove" : "show";

let settings = {};
try { settings = JSON.parse(fs.readFileSync(file, "utf8")); }
catch (e) { if (e.code !== "ENOENT") { console.error(`Couldn't read ${file}: ${e.message}. Fix it first; nothing changed.`); process.exit(1); } }

const isDerby = (h) => h && typeof h.command === "string" && (h.command.includes("claude-code-hook.mjs") || h.command.includes("claude-code-permission.mjs") || h.command.includes("claude-code-session-start.mjs"));
const hooks = settings.hooks || {};
for (const ev of [...EVENTS, "PermissionRequest"]) {
  // drop any earlier Derby entries, keep everything else exactly as it was
  hooks[ev] = (hooks[ev] || []).map((g) => Object.assign({}, g, { hooks: (g.hooks || []).filter((h) => !isDerby(h)) })).filter((g) => g.hooks.length);
  if (mode !== "remove") hooks[ev].push({ hooks: [ev === "PermissionRequest" ? permHook : { type: "command", command, async: true }] });
  // the last handoff for this project, only when switched on in Derby (otherwise it prints nothing)
  if (mode !== "remove" && ev === "SessionStart") hooks[ev].push({ hooks: [startHook] });
  if (!hooks[ev].length) delete hooks[ev];
}
const next = Object.assign({}, settings, { hooks });
if (!Object.keys(hooks).length) delete next.hooks;

if (mode === "show") {
  console.log(`This would add Derby's hook for ${EVENTS.join(", ")} to ${file}:\n`);
  console.log(JSON.stringify({ type: "command", command, async: true }, null, 2));
  console.log(`\nand, for PermissionRequest (waits so you can Allow or Deny from Derby):\n`);
  console.log(JSON.stringify(permHook, null, 2));
  console.log("\nRun again with --write to add it.");
  process.exit(0);
}
fs.mkdirSync(path.dirname(file), { recursive: true });
if (fs.existsSync(file)) fs.copyFileSync(file, file + ".derby-backup");
fs.writeFileSync(file, JSON.stringify(next, null, 2) + "\n");
console.log(mode === "write" ? `Added Derby's hooks to ${file}. Backup: ${file}.derby-backup\nStart the hub (node hub/server.mjs), then start a new Claude Code session.` : `Removed Derby's hooks from ${file}.`);
