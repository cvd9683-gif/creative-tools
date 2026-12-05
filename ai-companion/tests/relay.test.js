/* The phone relay and the hub's link to it: no chat text leaves the Mac, pairing works once, ntfy buzzes on your turn. */
import { test, after } from "node:test";
import assert from "node:assert/strict";
import http from "node:http";
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { createRelay, cleanBoard } from "../relay/server.mjs";
import { boardOf } from "../hub/relay.mjs";

const servers = [], procs = [];
after(() => { servers.forEach((s) => s.close()); procs.forEach((p) => p.kill()); });
async function startRelay() {
  const relay = createRelay();
  const s = http.createServer(relay.handle);
  await new Promise((r) => s.listen(0, "127.0.0.1", r));
  servers.push(s);
  return "http://127.0.0.1:" + s.address().port;
}
const j = (r) => r.json();
const req = (base, method, p, body, key) => fetch(base + p, { method, headers: Object.assign({ "content-type": "application/json" }, key ? { authorization: "Bearer " + key } : {}), body: body && JSON.stringify(body) });

test("board: only name, service, state and surface. Chat text never gets in", () => {
  const lane = { id: "a", task: "Palettes", service: "claude", state: "your_turn", surface: "terminal", turns: [{ prompt: "SECRET PROMPT", reply: "SECRET REPLY" }], lastPrompt: "SECRET PROMPT", steps: [{ label: "Reading files" }], permission: { detail: "rm -rf x" } };
  const b = boardOf([lane]);
  assert.deepEqual(Object.keys(b[0]).sort(), ["id", "name", "service", "since", "state", "surface"]);
  assert.ok(!JSON.stringify(b).includes("SECRET") && !JSON.stringify(b).includes("rm -rf"));
  assert.equal(boardOf([lane, Object.assign({}, lane, { id: "b" })], { hideNames: true })[1].name, "Claude chat 2");
  // and the relay drops anything extra even if a Mac sent it
  const c = cleanBoard({ lanes: [{ id: "x", name: "n", service: "nope", state: "weird", turns: ["SECRET"], prompt: "SECRET" }] });
  assert.ok(!JSON.stringify(c).includes("SECRET"));
  assert.equal(c[0].service, "imported"); assert.equal(c[0].state, "idle");
});

test("relay: room, code, pair once, board, long-poll, wrong keys refused", async () => {
  const base = await startRelay();
  const { room, macKey } = await j(await req(base, "POST", "/v1/rooms"));
  assert.equal((await req(base, "POST", "/v1/rooms/" + room + "/code", null, "wrong")).status, 401);
  const { code } = await j(await req(base, "POST", "/v1/rooms/" + room + "/code", null, macKey));
  assert.match(code, /^[A-Z2-9]{6}$/);
  const pair = await req(base, "POST", "/v1/pair", { code: code.toLowerCase().slice(0, 3) + " " + code.slice(3) });
  assert.equal(pair.status, 200);
  const { phoneKey } = await j(pair);
  assert.equal((await req(base, "POST", "/v1/pair", { code })).status, 404, "a code works once");
  assert.equal((await req(base, "GET", "/v1/rooms/" + room + "/board", null, macKey)).status, 401, "the Mac key can't read as a phone");
  assert.equal((await req(base, "PUT", "/v1/rooms/" + room + "/board", { lanes: [] }, phoneKey)).status, 401, "a phone can't write");

  const first = await j(await req(base, "GET", "/v1/rooms/" + room + "/board", null, phoneKey));
  const waiting = req(base, "GET", "/v1/rooms/" + room + "/board?wait=5&since=" + first.at, null, phoneKey).then(j);
  await new Promise((r) => setTimeout(r, 100));
  await req(base, "PUT", "/v1/rooms/" + room + "/board", { lanes: [{ id: "1", name: "Palettes", service: "chatgpt", state: "working", surface: "browser" }] }, macKey);
  const b = await waiting;
  assert.equal(b.lanes[0].name, "Palettes");
  assert.ok(b.at > first.at);

  await req(base, "DELETE", "/v1/rooms/" + room + "/phones", null, macKey);
  assert.equal((await req(base, "GET", "/v1/rooms/" + room + "/board", null, phoneKey)).status, 401, "unpaired");
});

test("relay: guessing codes is slowed down", async () => {
  const base = await startRelay();
  let last;
  for (let i = 0; i < 11; i++) last = await req(base, "POST", "/v1/pair", { code: "AAAAAA" });
  assert.equal(last.status, 429);
});

test("hub → relay and ntfy: Claude Code lane reaches the phone without its prompt, and your turn buzzes once", async () => {
  const relayBase = await startRelay();
  const buzzes = [];
  const ntfy = http.createServer((q, s) => { let b = ""; q.on("data", (c) => (b += c)); q.on("end", () => { buzzes.push({ path: q.url, body: b, title: q.headers.title }); s.end("{}"); }); });
  await new Promise((r) => ntfy.listen(0, "127.0.0.1", r)); servers.push(ntfy);

  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "derby-relay-"));
  const port = 45000 + Math.floor(Math.random() * 900);
  const hub = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(port), DERBY_STATE: path.join(dir, "s.json"), HOME: dir }, stdio: "ignore" });
  procs.push(hub);
  const base = "http://127.0.0.1:" + port;
  for (let i = 0; i < 50; i++) { try { await fetch(base + "/api/state"); break; } catch { await new Promise((r) => setTimeout(r, 100)); } }
  const token = fs.readFileSync(path.join(dir, "mac-token"), "utf8").trim();
  const mac = (body) => fetch(base + "/api/phone", { method: body ? "POST" : "GET", headers: { "content-type": "application/json", "x-derby-mac": token }, body: body && JSON.stringify(body) });

  assert.equal((await fetch(base + "/api/phone")).status, 403, "only the Mac app");
  assert.equal((await fetch(base + "/api/phone", { method: "POST", headers: { "content-type": "application/json", origin: "chrome-extension://abc", "x-derby-mac": token }, body: '{"action":"code"}' })).status, 403, "not from a page");
  assert.equal((await mac({ action: "connect", url: "http://example.com" })).status, 400, "https only, except this computer");
  assert.equal((await mac({ action: "connect", url: relayBase })).status, 200);
  await mac({ action: "ntfy", on: true, server: undefined });
  const cfg = JSON.parse(fs.readFileSync(path.join(dir, "phone.json"), "utf8"));
  assert.equal(fs.statSync(path.join(dir, "phone.json")).mode & 0o777, 0o600);
  cfg.ntfy.server = "http://127.0.0.1:" + ntfy.address().port; // point at the fake ntfy (the route only takes https)
  fs.writeFileSync(path.join(dir, "phone.json"), JSON.stringify(cfg));
  // restart the hub so it reads the edited file
  hub.kill(); await new Promise((r) => setTimeout(r, 200));
  const hub2 = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(port), DERBY_STATE: path.join(dir, "s.json"), HOME: dir }, stdio: "ignore" });
  procs.push(hub2);
  for (let i = 0; i < 50; i++) { try { await fetch(base + "/api/state"); break; } catch { await new Promise((r) => setTimeout(r, 100)); } }
  const token2 = fs.readFileSync(path.join(dir, "mac-token"), "utf8").trim();
  const { code } = await (await fetch(base + "/api/phone", { method: "POST", headers: { "content-type": "application/json", "x-derby-mac": token2 }, body: '{"action":"code"}' })).json();
  const { room, phoneKey } = await j(await req(relayBase, "POST", "/v1/pair", { code }));

  const hook = (b) => fetch(base + "/api/claude-code", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(Object.assign({ session_id: "s1", cwd: "/x/creative-tools" }, b)) });
  await hook({ hook_event_name: "UserPromptSubmit", prompt: "SECRET PROMPT" });
  await new Promise((r) => setTimeout(r, 1400));
  let board = await j(await req(relayBase, "GET", "/v1/rooms/" + room + "/board", null, phoneKey));
  assert.equal(board.lanes[0].state, "working");
  assert.equal(board.lanes[0].surface, "terminal");
  assert.ok(!JSON.stringify(board).includes("SECRET"));

  await hook({ hook_event_name: "Stop", last_assistant_message: "SECRET REPLY" });
  await new Promise((r) => setTimeout(r, 1400));
  board = await j(await req(relayBase, "GET", "/v1/rooms/" + room + "/board", null, phoneKey));
  assert.equal(board.lanes[0].state, "your_turn");
  assert.ok(!JSON.stringify(board).includes("SECRET"));
  assert.equal(buzzes.length, 1);
  assert.equal(buzzes[0].path, "/" + cfg.ntfy.topic);
  assert.match(buzzes[0].body, /creative-tools.*: your turn/);
  assert.ok(!buzzes[0].body.includes("SECRET"));
});

test("cloud sessions: hook → relay → hub row, no text on the way; a relay restart keeps the keys", async () => {
  const { createRelay } = await import("../relay/server.mjs");
  const http = await import("node:http");
  const { execFile } = await import("node:child_process");
  const secret = "test-secret-" + Date.now();
  const start = () => new Promise((r) => { const s = http.createServer(createRelay({ secret }).handle).listen(0, "127.0.0.1", () => r(s)); });
  let relay = await start();
  const port = relay.address().port, relayBase = "http://127.0.0.1:" + port;
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "cloud-"));
  const hubPort = 47875, base = "http://127.0.0.1:" + hubPort;
  const hub = spawn("node", ["hub/server.mjs"], { env: { ...process.env, DERBY_PORT: String(hubPort), DERBY_STATE: path.join(dir, "s.json"), CODEX_HOME: dir }, stdio: "ignore" });
  try {
    for (let i = 0; i < 50; i++) { try { await fetch(base + "/api/state"); break; } catch { await new Promise((r) => setTimeout(r, 100)); } }
    const token = fs.readFileSync(path.join(dir, "mac-token"), "utf8").trim();
    const mac = async (b) => (await fetch(base + "/api/phone", { method: "POST", headers: { "content-type": "application/json", "x-derby-mac": token }, body: JSON.stringify(b) })).json();
    await mac({ action: "connect", url: relayBase });
    const { cloudKey, room } = await mac({ action: "cloudKey" });
    assert.ok(cloudKey && room);
    const sid = "cs-" + process.pid + "-" + Date.now(); // a fresh id, so no prompt count is left over from an earlier run
    // run the hook without blocking this process: the relay under test lives here and has to answer it
    const hook = (b) => new Promise((resolve) => {
      const c = execFile("node", ["hub/claude-code-cloud-hook.mjs"], { env: { ...process.env, DERBY_CLOUD_TEST: "1", DERBY_CLOUD_TIMEOUT_MS: "15000", DERBY_RELAY_URL: relayBase, DERBY_ROOM: room, DERBY_CLOUD_KEY: cloudKey } }, () => resolve());
      c.stdin.end(JSON.stringify(Object.assign({ session_id: sid, cwd: "/home/user/creative-tools" }, b)));
    });
    const lanes = async () => (await (await fetch(base + "/api/state")).json()).state.lanes.filter((l) => l.key.startsWith("cloud:"));
    const wait = async (fn) => { for (let i = 0; i < 200; i++) { const v = await fn(); if (v) return v; await new Promise((r) => setTimeout(r, 150)); } throw new Error("timed out"); };

    await hook({ hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: { command: "SECRET" } }); // before any message: nothing
    await hook({ hook_event_name: "UserPromptSubmit", prompt: "SECRET PROMPT" });
    await hook({ hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: { command: "rm SECRET" } });
    let l = await wait(async () => (await lanes()).find((x) => x.state === "working" && x.steps?.length));
    assert.equal(l.task, "creative-tools · cloud 1");
    assert.equal(l.surface, "cloud");
    assert.equal(l.steps.at(-1).label, "Running a command");
    assert.ok(!JSON.stringify(await lanes()).includes("SECRET"));

    // the relay restarts (a free host sleeping): same secret, so the same keys still work
    relay.close(); relay.closeAllConnections(); relay = await new Promise((r) => { const s = http.createServer(createRelay({ secret }).handle).listen(port, "127.0.0.1", () => r(s)); });
    await hook({ hook_event_name: "Stop", last_assistant_message: "SECRET REPLY" });
    l = await wait(async () => (await lanes()).find((x) => x.state === "your_turn"));
    assert.ok(l);
    await hook({ hook_event_name: "SessionEnd" });
    await wait(async () => (await lanes()).length === 0);
    // a wrong key is refused
    const bad = await fetch(relayBase + "/v1/rooms/" + room + "/cloud/x", { method: "PUT", headers: { "content-type": "application/json", authorization: "Bearer nope" }, body: "{}" });
    assert.equal(bad.status, 401);
  } finally { hub.kill(); relay.close(); }
});
