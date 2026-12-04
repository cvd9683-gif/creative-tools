/* Derby relay: lets the iPhone see the Mac's tracks from anywhere, and lets cloud Claude Code sessions tell the Mac
   how they're doing.

   What passes through: for each chat its name, service, state, where it lives and (cloud sessions) the current step
   ("Running a command"). Never chat text, prompts, replies or files. Everything is kept in memory only.

   Keys are signed with RELAY_SECRET instead of stored, so a free host that sleeps or restarts loses nothing that
   matters: the Mac sends its board again on the next change, and paired phones and cloud sessions stay paired.
   Lost on restart: a pairing code not yet used (make a new one) and "unpair" for phones (see DELETE /phones).

   Node, no dependencies. Start:  RELAY_SECRET=<long random> node relay/server.mjs      (PORT, default 8787)
   Without RELAY_SECRET it makes one per start (fine on your Mac; on a host every restart would unpair everything).

   API (JSON):
     POST   /v1/rooms                          → {room, macKey}                  the Mac makes its room once
     PUT    /v1/rooms/:room/board      (mac)   {lanes:[…]} → {ok}                the Mac sends the board
     POST   /v1/rooms/:room/code       (mac)   → {code, expiresIn}               a short code to type on the phone
     DELETE /v1/rooms/:room/phones     (mac)   → {ok}                            unpair every phone (until a restart; rotate the room for good)
     POST   /v1/pair                           {code} → {room, phoneKey}         the phone trades the code for a key
     GET    /v1/rooms/:room/board      (phone) ?since=&wait= → {lanes, at}       long-poll
     POST   /v1/rooms/:room/cloud-key  (mac)   → {cloudKey}                      a key for cloud Claude Code sessions
     PUT    /v1/rooms/:room/cloud/:id  (cloud) {name, state, step, prompts} → {ok}  a cloud session's status
     DELETE /v1/rooms/:room/cloud/:id  (cloud) → {ok}                            the session ended
     GET    /v1/rooms/:room/cloud      (mac)   ?since=&wait= → {sessions, at}    long-poll, for the hub
   (mac), (phone) and (cloud) mean: Authorization: Bearer <that key>. */
import http from "node:http";
import crypto from "node:crypto";

const SERVICES = new Set(["claude", "chatgpt", "grok", "gemini", "imported", "codex"]);
const STATES = new Set(["working", "your_turn", "idle", "unreadable"]);
const SURFACES = new Set(["terminal", "browser", "app", "pasted", "cloud"]);
const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // no 0/O, 1/I/L
const CODE_TTL = 10 * 60e3;
const IDLE_TTL = 30 * 24 * 3600e3; // a room nobody touched for 30 days is dropped from memory
const CLOUD_TTL = 6 * 3600e3;      // a cloud session not heard from for 6 hours is dropped
const MAX_WAIT = 25;

const same = (a, b) => typeof a === "string" && typeof b === "string" && a.length === b.length && crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b));
const token = (n = 24) => crypto.randomBytes(n).toString("base64url");
const clip = (v, n) => String(v ?? "").replace(/\s+/g, " ").trim().slice(0, n);

/** Only these fields, cut to size. Anything else the Mac sends is dropped, so chat text can't end up here by mistake. */
export function cleanBoard(b) {
  const lanes = Array.isArray(b?.lanes) ? b.lanes.slice(0, 30) : [];
  return lanes.map((l, i) => ({
    id: clip(l?.id ?? i, 40),
    name: clip(l?.name ?? "Chat", 80) || "Chat",
    service: SERVICES.has(l?.service) ? l.service : "imported",
    state: STATES.has(l?.state) ? l.state : "idle",
    surface: SURFACES.has(l?.surface) ? l.surface : "browser",
    since: Number.isFinite(l?.since) ? Math.round(l.since) : null,
  }));
}

/** A cloud session's status: name, state, a step label from a fixed list's wording, and how many prompts (a number). */
export function cleanCloud(id, b, at) {
  return {
    id: clip(id, 80),
    name: clip(b?.name ?? "Cloud session", 60) || "Cloud session",
    state: STATES.has(b?.state) ? b.state : "idle",
    step: b?.step ? clip(b.step, 40) : null,
    prompts: Number.isInteger(b?.prompts) && b.prompts >= 0 ? Math.min(b.prompts, 10000) : 0,
    at,
  };
}

export function createRelay({ secret = process.env.RELAY_SECRET, now = () => Date.now() } = {}) {
  if (!secret) { secret = token(32); if (process.env.NODE_ENV !== "test") console.warn("[relay] no RELAY_SECRET: keys last until this process stops"); }
  const sign = (o) => { const p = Buffer.from(JSON.stringify(o)).toString("base64url"); return p + "." + crypto.createHmac("sha256", secret).update(p).digest("base64url"); };
  const read = (t) => {
    const [p, sig] = String(t || "").split(".");
    if (!p || !sig || !same(sig, crypto.createHmac("sha256", secret).update(p).digest("base64url"))) return null;
    try { return JSON.parse(Buffer.from(p, "base64url").toString("utf8")); } catch { return null; }
  };

  // room -> {board, code, cloud: Map(id -> session), cloudAt, unpairedBefore, touched}; made on first use
  const rooms = new Map();
  const roomOf = (id) => { let r = rooms.get(id); if (!r) { r = { board: { lanes: [], at: 0 }, code: null, cloud: new Map(), cloudAt: 0, unpairedBefore: 0, touched: now() }; rooms.set(id, r); } return r; };
  const codes = new Map(); // code -> {room, until}
  const waiters = new Map(); // "board:" | "cloud:" + room -> Set(fn)
  const wake = (k) => { for (const fn of waiters.get(k) || []) fn(); };

  const hits = new Map();
  const limited = (ip, kind, max, windowMs) => {
    const k = kind + ":" + ip, t = now(), h = (hits.get(k) || []).filter((x) => t - x < windowMs);
    h.push(t); hits.set(k, h);
    return h.length > max;
  };

  const sweep = () => {
    const t = now();
    for (const [c, v] of codes) if (v.until < t) codes.delete(c);
    for (const [id, r] of rooms) {
      if (t - r.touched > IDLE_TTL) { rooms.delete(id); continue; }
      for (const [sid, s] of r.cloud) if (t - s.at > CLOUD_TTL) { r.cloud.delete(sid); r.cloudAt = t; }
    }
    for (const [k, h] of hits) if (!h.some((x) => t - x < 3600e3)) hits.delete(k);
  };

  /** The key's claims if it's a valid `kind` key for `room`, else null. */
  const auth = (req, room, kind) => {
    const m = /^Bearer (\S+)$/.exec(req.headers.authorization || ""); if (!m) return null;
    const c = read(m[1]);
    if (!c || c.r !== room || c.k !== kind) return null;
    if (kind === "phone" && rooms.get(room)?.unpairedBefore > c.t) return null;
    return c;
  };

  const longPoll = (req, res, key, since, wait, current, send) => {
    if (!wait || current().at > since) return send(200, current());
    let done = false;
    const set = waiters.get(key) || new Set(); waiters.set(key, set);
    const finish = () => { if (done) return; done = true; set.delete(finish); clearTimeout(timer); if (!res.writableEnded) send(200, current()); };
    const timer = setTimeout(finish, wait * 1000);
    set.add(finish);
    req.on("close", () => { done = true; set.delete(finish); clearTimeout(timer); });
  };

  async function handle(req, res) {
    const url = new URL(req.url, "http://relay");
    const ip = (req.headers["x-forwarded-for"] || "").split(",")[0].trim() || req.socket.remoteAddress || "?";
    const send = (code, obj) => { res.writeHead(code, { "content-type": "application/json", "cache-control": "no-store" }); res.end(JSON.stringify(obj)); };
    const parts = url.pathname.split("/").filter(Boolean); // v1 rooms :room what :id
    const since = Number(url.searchParams.get("since")) || 0;
    const wait = Math.min(MAX_WAIT, Math.max(0, Number(url.searchParams.get("wait")) || 0));
    try {
      if (req.method === "GET" && (url.pathname === "/health" || url.pathname === "/")) return send(200, { ok: true, name: "Derby relay" });
      if (parts[0] !== "v1") return send(404, { error: "not found" });

      if (req.method === "POST" && url.pathname === "/v1/rooms") {
        if (limited(ip, "room", 10, 3600e3)) return send(429, { error: "too many rooms from here; try later" });
        const room = token(12);
        roomOf(room);
        return send(200, { room, macKey: sign({ r: room, k: "mac" }) });
      }

      if (req.method === "POST" && url.pathname === "/v1/pair") {
        if (limited(ip, "pair", 10, 10 * 60e3)) return send(429, { error: "too many tries; wait 10 minutes" });
        const b = await body(req);
        const code = String(b.code || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
        if (code.length !== 6) return send(400, { error: "the code is 6 letters and numbers" });
        const c = codes.get(code);
        if (!c || c.until < now()) return send(404, { error: "that code didn't match. Check it on the Mac, or make a new one" });
        codes.delete(code); // one use
        roomOf(c.room).touched = now();
        return send(200, { room: c.room, phoneKey: sign({ r: c.room, k: "phone", t: now(), n: token(6) }) });
      }

      if (parts[1] === "rooms" && parts[2]) {
        const room = parts[2], what = parts[3], id = parts[4];
        const r = () => { const x = roomOf(room); x.touched = now(); return x; };

        if (what === "board" && req.method === "PUT") {
          if (!auth(req, room, "mac")) return send(401, { error: "not this Mac's room" });
          if (limited(room, "put", 120, 60e3)) return send(429, { error: "slow down" });
          const x = r(); x.board = { lanes: cleanBoard(await body(req)), at: now() };
          wake("board:" + room);
          return send(200, { ok: true, at: x.board.at });
        }
        if (what === "code" && req.method === "POST") {
          if (!auth(req, room, "mac")) return send(401, { error: "not this Mac's room" });
          let code = ""; for (const byte of crypto.randomBytes(6)) code += CODE_ALPHABET[byte % CODE_ALPHABET.length];
          codes.set(code, { room, until: now() + CODE_TTL });
          return send(200, { code, expiresIn: CODE_TTL / 1000 });
        }
        if (what === "phones" && req.method === "DELETE") {
          if (!auth(req, room, "mac")) return send(401, { error: "not this Mac's room" });
          r().unpairedBefore = now() + 1;
          for (const [c, v] of codes) if (v.room === room) codes.delete(c);
          return send(200, { ok: true });
        }
        if (what === "board" && req.method === "GET") {
          if (!auth(req, room, "phone")) return send(401, { error: "this phone isn't paired. Pair it again with a code from the Mac" });
          const x = r();
          return longPoll(req, res, "board:" + room, since, wait, () => x.board, send);
        }
        if (what === "cloud-key" && req.method === "POST") {
          if (!auth(req, room, "mac")) return send(401, { error: "not this Mac's room" });
          return send(200, { cloudKey: sign({ r: room, k: "cloud", n: token(6) }) });
        }
        if (what === "cloud" && id && (req.method === "PUT" || req.method === "DELETE")) {
          if (!auth(req, room, "cloud")) return send(401, { error: "this cloud session's key isn't for this room" });
          if (limited(room, "cloud", 240, 60e3)) return send(429, { error: "slow down" });
          const x = r(), t = now();
          if (req.method === "PUT") { if (x.cloud.size >= 30 && !x.cloud.has(id)) return send(429, { error: "too many cloud sessions" }); x.cloud.set(id, cleanCloud(id, await body(req), t)); }
          else x.cloud.delete(id);
          x.cloudAt = t;
          wake("cloud:" + room);
          return send(200, { ok: true, at: t });
        }
        if (what === "cloud" && !id && req.method === "GET") {
          if (!auth(req, room, "mac")) return send(401, { error: "not this Mac's room" });
          const x = r();
          return longPoll(req, res, "cloud:" + room, since, wait, () => ({ sessions: [...x.cloud.values()], at: x.cloudAt }), send);
        }
      }
      return send(404, { error: "not found" });
    } catch (e) {
      return send(400, { error: e.message });
    }
  }

  return { handle, sweep, rooms };
}

function body(req) {
  return new Promise((resolve, reject) => {
    let n = 0; const chunks = [];
    req.on("data", (c) => { n += c.length; if (n > 64_000) { reject(new Error("too large")); req.destroy(); } else chunks.push(c); });
    req.on("end", () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString("utf8") || "{}")); } catch { reject(new Error("bad JSON")); } });
    req.on("error", reject);
  });
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const PORT = Number(process.env.PORT) || 8787;
  const relay = createRelay();
  setInterval(relay.sweep, 60e3).unref();
  http.createServer(relay.handle).listen(PORT, () => console.log(`Derby relay on :${PORT}`));
}
