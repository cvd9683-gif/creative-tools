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
