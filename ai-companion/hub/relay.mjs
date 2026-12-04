/* The hub's link to the phone: the relay (so Derby for iPhone sees the tracks anywhere) and ntfy (so the phone buzzes
   on "your turn"). Both are off until Cathy turns them on from the Mac.

   What leaves this Mac: for each chat its name (or "Claude chat 1" with Hide names on), service, state and where it
   lives. Never chat text, prompts, replies, steps, files or permissions. ntfy gets one line: "<name>: your turn".

   Settings live in ~/.derby/phone.json (mode 600): {relayUrl, room, macKey, ntfy: {on, server, topic}, hideNames}. */
import fs from "node:fs";
import crypto from "node:crypto";
import { SERVICE_NAME } from "../extension/shared/model.js";

const PHONE_STATES = { working: "working", your_turn: "your_turn", idle: "idle", unreadable: "unreadable" };

/** The board the phone sees. Pure, so it's easy to test that no chat text gets in. */
export function boardOf(lanes, { hideNames = false } = {}) {
  const n = {};
  return (lanes || []).filter((l) => l.joined !== false).map((l) => {
    n[l.service] = (n[l.service] || 0) + 1;
    return {
      id: String(l.id),
      // A name made from your own first message (Claude Code, Codex) stays on the Mac: the phone gets the folder instead
      name: hideNames ? (SERVICE_NAME[l.service] || "AI") + " chat " + n[l.service]
        : l.namedFromPrompt ? (l.cwd ? String(l.cwd).split("/").filter(Boolean).pop() : (SERVICE_NAME[l.service] || "AI") + " chat " + n[l.service]).slice(0, 80)
        : String(l.task || "Chat").slice(0, 80),
      service: l.service,
      state: PHONE_STATES[l.state] || "idle",
      surface: l.surface || (l.chatUrl ? "browser" : "app"),
      since: l.state === "working" && l.replyStartedAt ? l.replyStartedAt : null,
    };
  });
}

export function createPhoneLink({ file, getLanes, onCloud = () => {}, fetch: f = globalThis.fetch, log = console }) {
  let cfg = {};
  try { cfg = JSON.parse(fs.readFileSync(file, "utf8")); } catch {}
  const write = () => { fs.writeFileSync(file, JSON.stringify(cfg, null, 2), { mode: 0o600 }); try { fs.chmodSync(file, 0o600); } catch {} };
  const call = async (method, path, body, key) => {
    const r = await f(cfg.relayUrl.replace(/\/$/, "") + path, {
      method, headers: Object.assign({ "content-type": "application/json" }, key ? { authorization: "Bearer " + key } : {}),
      body: body ? JSON.stringify(body) : undefined,
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw Object.assign(new Error(j.error || "The relay said no (" + r.status + ")."), { status: r.status });
    return j;
  };

  // ---- the board: sent a second after a change, and only when it changed ----
  let lastSent = "", timer = null, lastError = null, lastAt = null;
  const prevState = new Map(); // lane id -> state, for ntfy
  const buzzedAt = new Map();

  async function push() {
    if (!cfg.room || !cfg.macKey) return;
    const board = boardOf(getLanes(), { hideNames: !!cfg.hideNames });
    const text = JSON.stringify(board);
    if (text === lastSent) return;
    try { await call("PUT", "/v1/rooms/" + cfg.room + "/board", { lanes: board }, cfg.macKey); lastSent = text; lastError = null; lastAt = Date.now(); }
    catch (e) { lastError = e.message; log.error("[derby] relay:", e.message); }
  }

  async function buzz(lanes) {
    const board = boardOf(lanes, { hideNames: !!cfg.hideNames });
    const now = Date.now();
    for (const l of board) {
      const was = prevState.get(l.id);
      prevState.set(l.id, l.state);
      if (!cfg.ntfy?.on || !cfg.ntfy.topic || l.state !== "your_turn" || was === undefined || was === "your_turn") continue;
      if (now - (buzzedAt.get(l.id) || 0) < 30e3) continue; // once per chat per half minute at most
      buzzedAt.set(l.id, now);
      try {
        await f((cfg.ntfy.server || "https://ntfy.sh").replace(/\/$/, "") + "/" + cfg.ntfy.topic, {
          method: "POST", body: l.name + ": your turn",
          headers: { title: "Derby", tags: "horse_racing", priority: "default" },
        });
      } catch (e) { log.error("[derby] ntfy:", e.message); }
    }
  }

  // ---- cloud Claude Code sessions: the hub long-polls the relay and hands each list to onCloud ----
  let cloudSince = 0, cloudRun = 0, cloudErr = null;
  async function pullCloud(run) {
    let backoff = 2000;
    while (run === cloudRun && cfg.cloud && cfg.room) {
      try {
        const j = await call("GET", "/v1/rooms/" + cfg.room + "/cloud?wait=25&since=" + cloudSince, null, cfg.macKey);
        if (run !== cloudRun) return;
        if (j.at !== cloudSince || !cloudSince) { cloudSince = j.at || 0; onCloud(Array.isArray(j.sessions) ? j.sessions : []); }
        cloudErr = null; backoff = 2000;
        if (!j.at) await new Promise((r) => setTimeout(r, 1000)); // nothing yet: don't spin
      } catch (e) {
        cloudErr = e.message;
        await new Promise((r) => setTimeout(r, backoff)); backoff = Math.min(backoff * 2, 60e3);
      }
    }
  }
  const startCloud = () => { cloudRun++; cloudSince = 0; if (cfg.cloud && cfg.room) pullCloud(cloudRun); };

  const link = {
    /** Call on every hub change. */
    changed() {
      buzz(getLanes());
      clearTimeout(timer);
      timer = setTimeout(push, 1000);
    },
    /** What the Mac app shows. No keys. */
    status() {
      return {
        relay: cfg.room ? { url: cfg.relayUrl, connected: !lastError, lastSentAt: lastAt, error: lastError } : null,
        ntfy: cfg.ntfy?.topic ? { on: !!cfg.ntfy.on, server: cfg.ntfy.server || "https://ntfy.sh", topic: cfg.ntfy.topic } : null,
        hideNames: !!cfg.hideNames,
        cloud: cfg.cloud ? { on: true, error: cloudErr } : null,
      };
    },
    /** Make this Mac's room on a relay (once). */
    async connect(relayUrl) {
      if (!/^https?:\/\//.test(relayUrl || "")) throw Object.assign(new Error("Give the relay's address, starting with https://"), { status: 400 });
      if (!/^https:\/\//.test(relayUrl) && !/^http:\/\/(127\.0\.0\.1|localhost)(:|\/|$)/.test(relayUrl)) throw Object.assign(new Error("The relay must use https."), { status: 400 });
      cfg.relayUrl = relayUrl;
      const j = await call("POST", "/v1/rooms");
      cfg.room = j.room; cfg.macKey = j.macKey; lastSent = "";
      write(); push();
      return this.status();
    },
    /** A 6-character code to type on the phone, good for 10 minutes. */
    async code() {
      if (!cfg.room) throw Object.assign(new Error("Connect a relay first."), { status: 409 });
      return call("POST", "/v1/rooms/" + cfg.room + "/code", null, cfg.macKey);
    },
    async unpairPhones() {
      if (!cfg.room) return { ok: true };
      return call("DELETE", "/v1/rooms/" + cfg.room + "/phones", null, cfg.macKey);
    },
    disconnect() { delete cfg.room; delete cfg.macKey; delete cfg.relayUrl; delete cfg.cloud; lastSent = ""; write(); cloudRun++; onCloud([]); return this.status(); },
    /** A key for cloud Claude Code sessions to report to this Mac through the relay. Shown once; Derby keeps no copy. */
    async cloudKey() {
      if (!cfg.room) throw Object.assign(new Error("Connect a relay first."), { status: 409 });
      const j = await call("POST", "/v1/rooms/" + cfg.room + "/cloud-key", null, cfg.macKey);
      cfg.cloud = true; write(); startCloud();
      return { cloudKey: j.cloudKey, relayUrl: cfg.relayUrl, room: cfg.room };
    },
    cloudOff() { delete cfg.cloud; write(); cloudRun++; onCloud([]); return this.status(); },
    /** ntfy on or off. The first time makes a private random topic for the ntfy app to subscribe to. */
    ntfy(on, server) {
      cfg.ntfy = Object.assign({ topic: "derby-" + crypto.randomBytes(10).toString("hex") }, cfg.ntfy, { on: !!on }, server ? { server } : {});
      write();
      return this.status();
    },
    hideNames(on) { cfg.hideNames = !!on; lastSent = ""; write(); push(); return this.status(); },
    _push: push,
  };
  startCloud();
  return link;
}
