import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawn } from "node:child_process";

test("hub: a Claude Code row remembers its Terminal tab, and ignores anything that isn't a tty", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "open-"));
  const PORT = 47872;
  const h = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(PORT), DERBY_STATE: path.join(dir, "s.json"), CODEX_HOME: dir }, stdio: "ignore" });
  const post = (b) => fetch(`http://127.0.0.1:${PORT}/api/claude-code`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(b) });
  const lanes = async () => (await (await fetch(`http://127.0.0.1:${PORT}/api/state`)).json()).state.lanes;
  try {
    for (let i = 0; i < 40; i++) { try { await lanes(); break; } catch { await new Promise((r) => setTimeout(r, 150)); } }
    await post({ hook_event_name: "SessionStart", session_id: "t1", cwd: "/Users/c/proj", derby_tty: "/dev/ttys003", derby_term: "Apple_Terminal" });
    await post({ hook_event_name: "SessionStart", session_id: "t2", cwd: "/Users/c/proj", derby_tty: "; rm -rf ~", derby_term: "iTerm.app" });
    const [a, b] = await lanes();
    assert.equal(a.tty, "/dev/ttys003"); assert.equal(a.term, "Apple_Terminal");
    assert.equal(b.tty, undefined);
  } finally { h.kill(); }
});

test("hub: Claude Code chats in the same folder get different names, and keep their first name", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "name-"));
  const PORT = 47873;
  const h = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(PORT), DERBY_STATE: path.join(dir, "s.json"), CODEX_HOME: dir }, stdio: "ignore" });
  const post = (b) => fetch(`http://127.0.0.1:${PORT}/api/claude-code`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(b) });
  const lanes = async () => (await (await fetch(`http://127.0.0.1:${PORT}/api/state`)).json()).state.lanes;
  try {
    for (let i = 0; i < 40; i++) { try { await lanes(); break; } catch { await new Promise((r) => setTimeout(r, 150)); } }
    const cwd = "/Users/c/creative-tools";
    await post({ hook_event_name: "SessionStart", session_id: "n1", cwd });
    assert.equal((await lanes())[0].task, "creative-tools"); // before any message: the folder
    await post({ hook_event_name: "UserPromptSubmit", session_id: "n1", cwd, prompt: "Say hi in five words." });
    await post({ hook_event_name: "UserPromptSubmit", session_id: "n2", cwd, prompt: "Read the files in this folder and tell me in two sentences what this project is." });
    await post({ hook_event_name: "UserPromptSubmit", session_id: "n1", cwd, prompt: "Now in French" });
    const [a, b] = await lanes();
    assert.equal(a.task, "Say hi in five words");
    assert.equal(b.task, "Read the files in this folder and tell…");
    await post({ hook_event_name: "SessionStart", session_id: "n3", cwd, session_title: "Greeting in five words" });
    assert.equal((await lanes())[2].task, "Greeting in five words");
  } finally { h.kill(); }
});

test("hub: Claude Code's TaskCreate / TaskUpdate fill the checklist, and steps never show internal tool names", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "task-"));
  const PORT = 47874;
  const h = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(PORT), DERBY_STATE: path.join(dir, "s.json"), CODEX_HOME: dir }, stdio: "ignore" });
  const post = (b) => fetch(`http://127.0.0.1:${PORT}/api/claude-code`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(Object.assign({ session_id: "k", cwd: "/x/p" }, b)) });
  const lane = async () => (await (await fetch(`http://127.0.0.1:${PORT}/api/state`)).json()).state.lanes[0];
  try {
    for (let i = 0; i < 40; i++) { try { await lane(); break; } catch { await new Promise((r) => setTimeout(r, 150)); } }
    await post({ hook_event_name: "UserPromptSubmit", prompt: "Count the hub files" });
    await post({ hook_event_name: "PreToolUse", tool_name: "ToolSearch", tool_input: { query: "select:TaskCreate" } });
    assert.equal((await lane()).steps.at(-1).label, "Getting ready");
    await post({ hook_event_name: "PreToolUse", tool_name: "SomethingNew" });
    assert.equal((await lane()).steps.at(-1).label, "Working");
    for (const subject of ["List the files", "Count them", "Tell the count"]) await post({ hook_event_name: "PostToolUse", tool_name: "TaskCreate", tool_input: { subject, description: subject } });
    await post({ hook_event_name: "PostToolUse", tool_name: "TaskUpdate", tool_input: { taskId: "1", status: "completed" } });
    await post({ hook_event_name: "PostToolUse", tool_name: "TaskUpdate", tool_input: { taskId: "2", status: "in_progress" } });
    assert.deepEqual((await lane()).todos.map((t) => [t.content, t.status]), [["List the files", "completed"], ["Count them", "in_progress"], ["Tell the count", "pending"]]);
  } finally { h.kill(); }
});

test("hub: Make a handoff shows a .md file copied from Claude Code's transcript, and keeps it for the project", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "hofile-"));
  const PORT = 47876, cwd = "/Users/c/proj"; // its own port: relay.test.js uses 47875
  const tr = path.join(dir, "t.jsonl");
  fs.writeFileSync(tr, [
    { type: "user", message: { role: "user", content: "Fix the login bug" } },
    { type: "assistant", message: { content: [{ type: "text", text: "Looking at auth.js." }, { type: "tool_use", name: "Edit", input: { file_path: cwd + "/auth.js" } }, { type: "tool_use", name: "Bash", input: { command: "npm test", description: "Run the tests" } }] } },
    { type: "user", message: { content: [{ type: "tool_result", content: "ok" }] } },
    { type: "assistant", message: { content: [{ type: "text", text: "Fixed: the token expired early." }] } },
    { type: "user", isMeta: true, message: { content: "<system-reminder>x</system-reminder>" } },
  ].map((x) => JSON.stringify(x)).join("\n") + "\n");
  const downloads = path.join(dir, "Downloads");
  const h = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(PORT), DERBY_STATE: path.join(dir, "s.json"), CODEX_HOME: dir, DERBY_DOWNLOADS: downloads }, stdio: "ignore" });
  const api = (p, b) => fetch(`http://127.0.0.1:${PORT}${p}`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(b) }).then((r) => r.json());
  const state = async () => (await (await fetch(`http://127.0.0.1:${PORT}/api/state`)).json()).state;
  try {
    for (let i = 0; i < 40; i++) { try { await state(); break; } catch { await new Promise((r) => setTimeout(r, 150)); } }
    await api("/api/claude-code", { hook_event_name: "UserPromptSubmit", session_id: "h1", cwd, prompt: "Fix the login bug", transcript_path: tr });
    await api("/api/claude-code", { hook_event_name: "Stop", session_id: "h1", cwd, transcript_path: tr });
    const lane = (await state()).lanes[0];
    const preview = await api("/api/handoff-file", { laneId: lane.id });
    assert.equal(preview.path, undefined, "nothing is saved until Download");
    assert.equal(fs.existsSync(downloads), false);
    assert.equal(preview.project, "proj");
    const r = await api("/api/handoff-file", { laneId: lane.id, save: true });
    assert.match(r.name, /^fix-the-login-bug-handoff-\d{4}-\d{2}-\d{2}\.md$/);
    const text = fs.readFileSync(path.join(downloads, r.name), "utf8");
    assert.match(text, /## Goal\n> Fix the login bug/);
    assert.match(text, /Fixed: the token expired early\./);
    assert.match(text, /## Files changed\n- `auth\.js`/);
    assert.match(text, /- Ran: Run the tests/);
    assert.doesNotMatch(text, /system-reminder/);
    const again = await api("/api/handoff-file", { laneId: lane.id, save: true });
    assert.notEqual(again.name, r.name, "a second handoff the same day doesn't overwrite the first");
    assert.equal((await api("/api/reveal", { path: "/etc/passwd" })).error, "only a handoff file Derby just saved");
  } finally { h.kill(); }
});
