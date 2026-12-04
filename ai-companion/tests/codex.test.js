import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawn } from "node:child_process";
import { codexEvent, codexIdOf, createCodexWatcher } from "../hub/codex.mjs";

const ID = "0199a1b2-c3d4-7e5f-8a9b-0c1d2e3f4a5b";
const line = (type, extra = {}) => JSON.stringify({ timestamp: "2026-12-04T10:00:00Z", type: "event_msg", payload: Object.assign({ type }, extra) });

test("codex: reads both spellings of a turn's start and end, and messages", () => {
  assert.equal(codexEvent(line("task_started", { turn_id: "1" })).kind, "start");
  assert.equal(codexEvent(line("turn_started")).kind, "start");
  assert.equal(codexEvent(line("task_complete", { last_agent_message: "done" })).text, "done");
  assert.equal(codexEvent(line("turn_aborted", { reason: "interrupted" })).kind, "end");
  assert.equal(codexEvent(line("exec_approval_request")).kind, "ask");
  assert.deepEqual(codexEvent(line("user_message", { message: "hi" })), { kind: "user", at: Date.parse("2026-12-04T10:00:00Z"), text: "hi" });
  assert.equal(codexEvent(JSON.stringify({ type: "session_meta", payload: { id: ID, cwd: "/Users/c/proj" } })).cwd, "/Users/c/proj");
  assert.equal(codexEvent(JSON.stringify({ msg: { type: "task_started" } })).kind, "start"); // older wrapper
  assert.equal(codexEvent("not json"), null);
  assert.equal(codexEvent(line("token_count")), null);
  assert.equal(codexIdOf("/x/rollout-2026-12-04T10-00-00-" + ID + ".jsonl"), ID);
});

test("codex: the watcher reads only new lines, and a half-written line once it's finished", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "codex-"));
  const dir = path.join(root, "2026", "12", "04"); fs.mkdirSync(dir, { recursive: true });
  const f = path.join(dir, "rollout-2026-12-04T10-00-00-" + ID + ".jsonl");
  const got = [];
  const w = createCodexWatcher({ root, onEvent: (id, ev) => got.push(id + ":" + ev.kind), log: { error() {} } });
  fs.writeFileSync(f, line("user_message", { message: "a" }) + "\n" + line("task_started").slice(0, 20));
  w.poll();
  assert.deepEqual(got, [ID + ":user"]);
  fs.appendFileSync(f, line("task_started").slice(20) + "\n");
  w.poll(); w.poll();
  assert.deepEqual(got, [ID + ":user", ID + ":start"]);
});

test("codex: through the hub, a turn becomes a working row, then your turn", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "codexhub-"));
  const home = path.join(dir, "codex"), day = path.join(home, "sessions", "2026", "12", "04");
  fs.mkdirSync(day, { recursive: true });
  const f = path.join(day, "rollout-2026-12-04T10-00-00-" + ID + ".jsonl");
  // an old finished session: no row for it
  fs.writeFileSync(path.join(day, "rollout-old-11111111-2222-3333-4444-555555555555.jsonl"), [line("user_message", { message: "old" }), line("task_started"), line("task_complete")].join("\n") + "\n");
  fs.writeFileSync(f, JSON.stringify({ type: "session_meta", payload: { id: ID, cwd: "/Users/c/poster" } }) + "\n");
  const PORT = 47871;
  const h = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(PORT), DERBY_STATE: path.join(dir, "s.json"), CODEX_HOME: home }, stdio: "ignore" });
  const state = async () => (await (await fetch(`http://127.0.0.1:${PORT}/api/state`)).json()).state.lanes.filter((l) => l.key.startsWith("codex:"));
  const wait = async (fn) => { for (let i = 0; i < 40; i++) { try { const v = await fn(); if (v) return v; } catch {} await new Promise((r) => setTimeout(r, 200)); } throw new Error("timed out"); };
  try {
    await wait(async () => (await state()).length === 0 || null);
    assert.equal((await state()).length, 0);
    fs.appendFileSync(f, [line("user_message", { message: "make a poster" }), line("task_started")].join("\n") + "\n");
    const lane = await wait(async () => (await state()).find((l) => l.state === "working"));
    assert.equal(lane.service, "codex");
    assert.equal(lane.task, "poster · Codex");
    assert.equal(lane.surface, "terminal");
    fs.appendFileSync(f, [line("agent_message", { message: "Here it is." }), line("task_complete")].join("\n") + "\n");
    const done = await wait(async () => (await state()).find((l) => l.state !== "working"));
    assert.notEqual(done.state, "working");
    assert.equal((await state()).length, 1);
  } finally { h.kill(); }
});
