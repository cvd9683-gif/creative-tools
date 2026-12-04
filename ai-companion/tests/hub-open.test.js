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
