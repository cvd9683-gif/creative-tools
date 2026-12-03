/* The hub's /api/handoff and /api/suggest against a fake Claude API: no real key, no spending. */
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import http from "node:http";
import { spawn, execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const dir = fs.mkdtempSync(path.join(os.tmpdir(), "derby-hubapi-"));
let fake, calls = 0, lastBody;
const hubs = [];

async function startHub(env) {
  const port = 46000 + Math.floor(Math.random() * 900);
  const env2 = { ...process.env, DERBY_PORT: String(port), DERBY_STATE: path.join(dir, port + ".json"), HOME: dir, ...env };
  for (const k of Object.keys(env2)) if (env2[k] === undefined) delete env2[k];
  const h = spawn("node", ["hub/server.mjs"], { env: env2, stdio: "ignore" });
  hubs.push(h);
  const base = "http://127.0.0.1:" + port;
  for (let i = 0; i < 50; i++) { try { await fetch(base + "/api/state"); return base; } catch { await new Promise((r) => setTimeout(r, 100)); } }
  throw new Error("hub didn't start");
}
const post = (base, p, b) => fetch(base + p, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(b) });
const chat = { service: "chatgpt", task: "Palettes", transcript: [{ prompt: "Warm palette", reply: "A" }, { prompt: "Warmer", reply: "B" }, { prompt: "Warmer still", reply: "C" }] };

before(async () => {
  fake = http.createServer((req, res) => {
    let b = ""; req.on("data", (c) => (b += c)); req.on("end", () => {
      calls++; lastBody = { headers: req.headers, json: JSON.parse(b) };
      const text = lastBody.json.system.includes("handoff")
        ? JSON.stringify({ goal: "A warm palette", standing: "Leaning warm", changed: "Warmer", failed: "", nextStep: "Pick one", links: ["https://invented.example"], cites: { goal: "#1", standing: "#3", links: "", changed: "#2", failed: "", nextStep: "" } })
        : JSON.stringify({ swaps: [{ cite: [1, 2, 3], try: "A very warm palette, five colors", why: "Says how warm up front." }] });
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({ id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason: "end_turn", usage: { input_tokens: 1, output_tokens: 1 }, content: [{ type: "text", text }] }));
    });
  });
  await new Promise((r) => fake.listen(0, "127.0.0.1", r));
});
after(() => { hubs.forEach((h) => h.kill()); fake.close(); });

test("hub makes a handoff and prompt swaps with the key saved on this computer", async () => {
  const keyFile = path.join(dir, "key");
  execFileSync("node", ["hub/set-key.mjs"], { input: "sk-ant-api03-" + "x".repeat(30) + "\n", env: { ...process.env, DERBY_KEY_FILE: keyFile } });
  assert.equal(fs.statSync(keyFile).mode & 0o777, 0o600);
  const base = await startHub({ ANTHROPIC_API_KEY: undefined, DERBY_KEY_FILE: keyFile, ANTHROPIC_BASE_URL: "http://127.0.0.1:" + fake.address().port });

  const h = await post(base, "/api/handoff", chat);
  assert.equal(h.status, 200);
  const hj = await h.json();
  assert.equal(hj.goal, "A warm palette");
  assert.deepEqual(hj.links, []); // invented link dropped
  const sentKey = lastBody.headers["x-api-key"] || (lastBody.headers.authorization || "").replace(/^Bearer /, "");
  assert.equal(sentKey, "sk-ant-api03-" + "x".repeat(30));
  assert.equal(lastBody.json.model, "claude-opus-5-5");

  const s = await post(base, "/api/suggest", chat);
  assert.equal(s.status, 200);
  assert.deepEqual((await s.json()).swaps[0].cite, [1, 2, 3]);
});

test("hub refuses empty chats without calling Claude, and other websites can't use the key", async () => {
  const base = await startHub({ ANTHROPIC_API_KEY: "sk-ant-test", ANTHROPIC_BASE_URL: "http://127.0.0.1:" + fake.address().port });
  const before = calls;
  assert.equal((await post(base, "/api/handoff", { transcript: [] })).status, 400);
  const r = await fetch(base + "/api/handoff", { method: "POST", headers: { "content-type": "application/json", origin: "https://evil.example" }, body: JSON.stringify(chat) });
  assert.equal(r.status, 403);
  assert.equal(calls, before);
});

test("with no key at all, the hub says so plainly", async () => {
  const base = await startHub({ ANTHROPIC_API_KEY: undefined, ANTHROPIC_AUTH_TOKEN: undefined, ANTHROPIC_PROFILE: undefined, DERBY_KEY_FILE: path.join(dir, "none"), XDG_CONFIG_HOME: dir, ANTHROPIC_BASE_URL: "http://127.0.0.1:" + fake.address().port });
  const r = await post(base, "/api/handoff", chat);
  const j = await r.json();
  assert.equal(r.status, 503, JSON.stringify(j));
  assert.equal(j.error, "not_configured");
});
