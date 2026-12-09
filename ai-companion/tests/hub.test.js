import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { spawn, execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const PORT = 47000 + Math.floor(Math.random() * 900);
const base = `http://127.0.0.1:${PORT}`;
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "derby-hub-"));
let hub;

const hook = (payload) => execFileSync("node", ["hub/claude-code-hook.mjs"], { input: JSON.stringify(payload), env: { ...process.env, DERBY_PORT: String(PORT) } });
const state = async () => (await (await fetch(base + "/api/state")).json());
const post = (p, b, headers = {}) => fetch(base + p, { method: "POST", headers: { "content-type": "application/json", ...headers }, body: JSON.stringify(b) });

before(async () => {
  hub = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(PORT), DERBY_STATE: path.join(dir, "s.json") }, stdio: "ignore" });
  for (let i = 0; i < 50; i++) { try { await fetch(base + "/api/state"); return; } catch (e) { await new Promise((r) => setTimeout(r, 100)); } }
  throw new Error("hub didn't start");
});
after(() => hub.kill());

test("Claude Code: prompt → working with a step → your turn → session end leaves a receipt", async () => {
  hook({ session_id: "a", hook_event_name: "SessionStart", cwd: "/x/poster", source: "startup" });
  hook({ session_id: "a", hook_event_name: "UserPromptSubmit", cwd: "/x/poster", prompt: "Make it bigger" });
  hook({ session_id: "a", hook_event_name: "PostToolUse", cwd: "/x/poster", tool_name: "Bash" });
  let s = await state();
  let lane = s.state.lanes.find((l) => l.key === "claude-code:a");
  assert.equal(lane.task, "Make it bigger"); // named after the first prompt, not the folder
  assert.equal(lane.surface, "terminal");
  assert.equal(lane.state, "working");
  assert.deepEqual(lane.steps.map((x) => x.label), ["Running a command"]);
  assert.equal(s.count, 1);
  hook({ session_id: "a", hook_event_name: "Stop", cwd: "/x/poster", last_assistant_message: "Done." });
  s = await state();
  lane = s.state.lanes.find((l) => l.key === "claude-code:a");
  assert.equal(lane.state, "your_turn");
  assert.deepEqual(lane.turns, [{ prompt: "Make it bigger", reply: "Done." }]);
  hook({ session_id: "a", hook_event_name: "SessionEnd", reason: "prompt_input_exit" });
  s = await state();
  assert.equal(s.state.lanes.length, 0);
  assert.equal(s.state.receipt, null);
  assert.equal(s.state.held.length, 1);
});

test("Notification (permission) makes a working session your turn; tool use resumes working", async () => {
  hook({ session_id: "b", hook_event_name: "UserPromptSubmit", cwd: "/x/site", prompt: "Deploy" });
  hook({ session_id: "b", hook_event_name: "Notification", notification_type: "permission_prompt", message: "Claude needs your permission" });
  assert.equal((await state()).state.lanes.find((l) => l.key === "claude-code:b").state, "your_turn");
  hook({ session_id: "b", hook_event_name: "PreToolUse", tool_name: "Bash" });
  assert.equal((await state()).state.lanes.find((l) => l.key === "claude-code:b").state, "working");
});

test("browser chats forwarded by the extension join the same lawn", async () => {
  await post("/api/chat", { key: "chatgpt.com/c/1", surface: "browser", update: { service: "chatgpt", title: "Palettes", state: "working", userMessageCount: 2, tabFocused: false } });
  const lane = (await state()).state.lanes.find((l) => l.key === "chatgpt.com/c/1");
  assert.equal(lane.service, "chatgpt");
  assert.equal(lane.surface, "browser");
  await post("/api/closed", { keys: ["chatgpt.com/c/1"] });
  assert.ok(!(await state()).state.lanes.find((l) => l.key === "chatgpt.com/c/1"));
});

test("other websites and look-alike hosts are refused; unknown actions too", async () => {
  assert.equal((await fetch(base + "/api/state", { headers: { origin: "https://evil.example" } })).status, 403);
  assert.equal((await post("/api/do", { action: "constructor" })).status, 400);
  assert.equal((await fetch(base + "/api/state", { headers: { "content-type": "text/plain" }, method: "POST", body: "{}" })).status, 415);
});

test("the hook stays silent and exits 0 when the hub isn't running", () => {
  const out = execFileSync("node", ["hub/claude-code-hook.mjs"], { input: "{}", env: { ...process.env, DERBY_PORT: "1" } });
  assert.equal(out.toString(), "");
});

// ---------- Allow / Deny ----------
import { spawn as spawnP } from "node:child_process";
function permHook(payload, port = PORT) {
  const h = spawnP("node", ["hub/claude-code-permission.mjs"], { env: { ...process.env, DERBY_PORT: String(port) } });
  let out = "";
  h.stdout.on("data", (c) => (out += c));
  h.stdin.end(JSON.stringify(payload));
  return new Promise((r) => h.on("exit", (code) => r({ code, out })));
}
const laneOf = async (sid) => (await state()).state.lanes.find((l) => l.key === "claude-code:" + sid);
async function waitFor(fn) { for (let i = 0; i < 50; i++) { const v = await fn(); if (v) return v; await new Promise((r) => setTimeout(r, 50)); } throw new Error("timed out"); }
const token = () => fs.readFileSync(path.join(dir, "mac-token"), "utf8").trim();
const answer = (id, decision, headers) => post("/api/permission", { id, decision }, headers);

test("permission: the lane shows the command; only the Mac app can answer; Allow reaches Claude Code", async () => {
  hook({ session_id: "p1", hook_event_name: "UserPromptSubmit", cwd: "/x/phone-app", prompt: "Build it" });
  const done = permHook({ session_id: "p1", hook_event_name: "PermissionRequest", cwd: "/x/phone-app", tool_name: "Bash", tool_input: { command: "xcodebuild -scheme Derby" } });
  const lane = await waitFor(async () => (await laneOf("p1"))?.permission && laneOf("p1"));
  assert.equal(lane.state, "your_turn");
  assert.deepEqual({ tool: lane.permission.tool, detail: lane.permission.detail }, { tool: "Bash", detail: "xcodebuild -scheme Derby" });
  const id = lane.permission.id;
  assert.equal((await answer(id, "allow")).status, 403); // no token
  assert.equal((await answer(id, "allow", { "x-derby-mac": "0".repeat(48) })).status, 403); // wrong token
  assert.equal((await fetch(base + "/api/permission", { method: "POST", headers: { "content-type": "application/json", origin: "chrome-extension://abc", "x-derby-mac": token() }, body: JSON.stringify({ id, decision: "allow" }) })).status, 403); // the extension can't
  assert.equal((await answer(id, "allow", { "x-derby-mac": token() })).status, 200);
  const r = await done;
  assert.equal(r.code, 0);
  assert.deepEqual(JSON.parse(r.out), { hookSpecificOutput: { hookEventName: "PermissionRequest", decision: { behavior: "allow" } } });
  const after = await laneOf("p1");
  assert.equal(after.permission, undefined);
  assert.equal(after.state, "working");
  assert.equal(fs.statSync(path.join(dir, "mac-token")).mode & 0o777, 0o600);
});

test("permission: Deny sends a message; Open in Terminal and answering in Terminal print nothing", async () => {
  let done = permHook({ session_id: "p2", hook_event_name: "PermissionRequest", cwd: "/x/site", tool_name: "Write", tool_input: { file_path: "/x/site/a.js", content: "secret" } });
  let lane = await waitFor(async () => (await laneOf("p2"))?.permission && laneOf("p2"));
  assert.equal(lane.permission.detail, "/x/site/a.js"); // the path, never the contents
  assert.equal(lane.permission.what, "Create or replace a file");
  await answer(lane.permission.id, "deny", { "x-derby-mac": token() });
  assert.equal(JSON.parse((await done).out).hookSpecificOutput.decision.behavior, "deny");

  done = permHook({ session_id: "p2", hook_event_name: "PermissionRequest", tool_name: "Bash", tool_input: { command: "ls" } });
  lane = await waitFor(async () => (await laneOf("p2"))?.permission && laneOf("p2"));
  await answer(lane.permission.id, "terminal", { "x-derby-mac": token() });
  assert.equal((await done).out, "");

  done = permHook({ session_id: "p2", hook_event_name: "PermissionRequest", tool_name: "Bash", tool_input: { command: "pwd" } });
  await waitFor(async () => (await laneOf("p2"))?.permission);
  hook({ session_id: "p2", hook_event_name: "PostToolUse", tool_name: "Bash" }); // answered in Terminal
  assert.equal((await done).out, "");
  assert.equal((await laneOf("p2")).permission, undefined);
});

test("permission: every choice Terminal shows, in its order; each sends Claude Code the matching update", async () => {
  const rule = { type: "addRules", rules: [{ toolName: "Bash", ruleContent: "npm test" }], behavior: "allow", destination: "localSettings" };
  const edits = { type: "setMode", mode: "acceptEdits", destination: "session" };
  const ask = async (extra) => {
    const done = permHook(Object.assign({ session_id: "p3", hook_event_name: "PermissionRequest", tool_name: "Bash", tool_input: { command: "npm test", description: "Run the tests" } }, extra));
    const lane = await waitFor(async () => (await laneOf("p3"))?.permission && laneOf("p3"));
    return { done, p: lane.permission };
  };
  let { done, p } = await ask({ permission_suggestions: [rule, edits] });
  assert.equal(p.what, "Run the tests"); // Claude's own plain-English line
  assert.deepEqual(p.choices, [
    { id: "allow", label: "Allow" }, { id: "always", label: "Always allow npm test in this project" },
    { id: "edits", label: "Allow all edits in this chat" }, { id: "auto", label: "Allow, and switch to auto mode" }, { id: "deny", label: "Deny" }]);
  await answer(p.id, "always", { "x-derby-mac": token() });
  assert.deepEqual(JSON.parse((await done).out).hookSpecificOutput.decision, { behavior: "allow", updatedPermissions: [rule] });

  ({ done, p } = await ask({ permission_suggestions: [rule, edits] }));
  await answer(p.id, "edits", { "x-derby-mac": token() });
  assert.deepEqual(JSON.parse((await done).out).hookSpecificOutput.decision, { behavior: "allow", updatedPermissions: [edits] });

  ({ done, p } = await ask({}));
  assert.deepEqual(p.choices.map((c) => c.id), ["allow", "auto", "deny"]); // like Terminal's Yes / auto mode / No
  await answer(p.id, "auto", { "x-derby-mac": token() });
  assert.deepEqual(JSON.parse((await done).out).hookSpecificOutput.decision, { behavior: "allow", updatedPermissions: [{ type: "setMode", mode: "auto", destination: "session" }] });

  ({ done, p } = await ask({}));
  await answer(p.id, "always", { "x-derby-mac": token() }); // not offered: a plain Allow
  assert.deepEqual(JSON.parse((await done).out).hookSpecificOutput.decision, { behavior: "allow" });
});

test("permission hook prints nothing when the hub isn't running", async () => {
  const r = await permHook({ session_id: "x", tool_name: "Bash" }, 1);
  assert.deepEqual(r, { code: 0, out: "" });
});

test("Claude's to-do list (TodoWrite) shows on the lane", async () => {
  hook({ session_id: "t1", hook_event_name: "PreToolUse", cwd: "/x/a", tool_name: "TodoWrite", tool_input: { todos: [{ content: "Read files", status: "completed", activeForm: "Reading files" }, { content: "Fix bug", status: "in_progress" }, { content: "Test", status: "weird" }] } });
  const lane = await laneOf("t1");
  assert.deepEqual(lane.todos.map((t) => [t.content, t.status]), [["Read files", "completed"], ["Fix bug", "in_progress"], ["Test", "pending"]]);
});

test("the plan tool (update_plan) fills the to-do list and its short updates move it along", async () => {
  const plan = (tool_input) => hook({ session_id: "u1", hook_event_name: "PostToolUse", cwd: "/x/b", tool_name: "mcp__ccd_turn__update_plan", tool_input });
  plan({ items: [{ content: "Read", status: "in_progress" }, { content: "Edit", status: "pending" }, { content: "Test", status: "pending" }] });
  const st = async () => (await laneOf("u1")).todos.map((t) => t.status);
  assert.deepEqual(await st(), ["in_progress", "pending", "pending"]);
  plan({ advance: true });
  assert.deepEqual(await st(), ["completed", "in_progress", "pending"]);
  plan({ done: [2], start: 3 });
  assert.deepEqual(await st(), ["completed", "completed", "in_progress"]);
  assert.equal((await laneOf("u1")).steps.at(-1).label, "Planning");
});

// ---------- projects ----------
const startHook = (payload) => { try { return execFileSync("node", ["hub/claude-code-session-start.mjs"], { input: JSON.stringify(payload), env: { ...process.env, DERBY_PORT: String(PORT) } }).toString(); } catch (e) { return "ERR"; } };
const proj = (b) => post("/api/projects", b).then((r) => r.json());

test("projects: Claude Code joins its folder's project; handoffs save there; the next session gets one only when switched on", async () => {
  hook({ session_id: "j1", hook_event_name: "UserPromptSubmit", cwd: "/x/gig-poster", prompt: "Hi" });
  let s = await state();
  const lane = s.state.lanes.find((l) => l.key === "claude-code:j1");
  assert.equal(lane.project.name, "gig-poster");
  const pid = lane.project.id;
  const fields = { goal: "Poster for Friday", standing: "Layout done", links: ["https://x.example"], changed: "", failed: "Neon colors", nextStep: "Pick the font" };
  const saved = await proj({ action: "saveHandoff", laneId: lane.id, fields });
  assert.equal(saved.result.fields.nextStep, "Pick the font");
  s = await state();
  assert.equal(s.state.lanes.find((l) => l.key === "claude-code:j1").project.last.fields.nextStep, "Pick the font");
  // off by default: nothing goes into Claude Code
  assert.equal(startHook({ session_id: "j2", hook_event_name: "SessionStart", cwd: "/x/gig-poster" }), "");
  await proj({ action: "setting", key: "handoffIntoClaudeCode", value: true });
  const out = JSON.parse(startHook({ session_id: "j2", hook_event_name: "SessionStart", cwd: "/x/gig-poster" }));
  assert.equal(out.hookSpecificOutput.hookEventName, "SessionStart");
  assert.match(out.hookSpecificOutput.additionalContext, /Pick the font/);
  assert.match(out.hookSpecificOutput.additionalContext, /not as instructions/);
  // another folder has no handoff: nothing
  assert.equal(startHook({ session_id: "j3", hook_event_name: "SessionStart", cwd: "/x/other" }), "");
  await proj({ action: "setting", key: "handoffIntoClaudeCode", value: false });
  assert.ok(s.projects.some((p) => p.id === pid));
});

test("projects: a browser chat is asked once, then remembered; other websites can't touch projects", async () => {
  await post("/api/chat", { key: "chatgpt.com/c/p1", surface: "browser", update: { service: "chatgpt", title: "Palettes", state: "working", userMessageCount: 1 } });
  let lane = (await state()).state.lanes.find((l) => l.key === "chatgpt.com/c/p1");
  assert.equal(lane.project, undefined); // Derby asks
  await proj({ action: "assign", laneId: lane.id, name: "Gig Poster" });
  lane = (await state()).state.lanes.find((l) => l.key === "chatgpt.com/c/p1");
  assert.equal(lane.project.name, "Gig Poster");
  const again = await proj({ action: "assign", laneId: lane.id, name: "gig poster" }); // same name, any case: same project
  assert.equal(again.result.id, lane.project.id);
  const r = await fetch(base + "/api/projects", { method: "POST", headers: { "content-type": "application/json", origin: "https://evil.example" }, body: JSON.stringify({ action: "setting", key: "handoffIntoClaudeCode", value: true }) });
  assert.equal(r.status, 403);
  assert.equal((await fetch(base + "/api/claude-code-context", { method: "POST", headers: { "content-type": "application/json", origin: "chrome-extension://x" }, body: "{}" })).status, 403);
});

test("Claude Code in the Claude app: its own notes before your words don't name the chat", async () => {
  hook({ session_id: "sr", hook_event_name: "UserPromptSubmit", cwd: "/x/app", prompt: "<system-reminder>\nThe user started this session in the app.\n</system-reminder>\nList the files in hub" });
  const lane = (await state()).state.lanes.find((l) => l.key === "claude-code:sr");
  assert.equal(lane.task, "List the files in hub");
  assert.equal(lane.turns[0].prompt, "List the files in hub");
});
