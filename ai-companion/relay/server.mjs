/* Derby relay: lets the iPhone see the Mac's tracks from anywhere.

   The Mac (hub) sends only the race board: for each chat its name, service, state and where it lives. Never chat
   text, prompts, replies, files or steps. The relay keeps the latest board in memory (and in RELAY_STORE if set) and
   hands it to phones that paired with a code the Mac showed.

   Node, no dependencies. Start:  node relay/server.mjs      (PORT, default 8787; RELAY_STORE to survive restarts)
   Nothing is deployed until Cathy says so. See relay/README.md.

   API (JSON):
     POST /v1/rooms                        → {room, macKey}                 the Mac makes its room once
     PUT  /v1/rooms/:room/board   (mac)    {lanes:[…]} → {ok}               the Mac sends the board
     POST /v1/rooms/:room/code    (mac)    → {code, expiresIn}              a short code to type on the phone
     DELETE /v1/rooms/:room/phones (mac)   → {ok}                           unpair every phone
     POST /v1/pair                         {code} → {room, phoneKey}        the phone trades the code for a key
     GET  /v1/rooms/:room/board   (phone)  ?since=<at>&wait=<s> → {lanes, at}  long-poll: answers when the board changes
   (mac) and (phone) mean: Authorization: Bearer <macKey | phoneKey>. Keys are stored only as hashes. */
import http from "node:http";
import fs from "node:fs";
import crypto from "node:crypto";

const SERVICES = new Set(["claude", "chatgpt", "grok", "gemini", "imported", "codex"]);
const STATES = new Set(["working", "your_turn", "idle", "unreadable"]);
const SURFACES = new Set(["terminal", "browser", "app", "pasted"]);
const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // no 0/O, 1/I/L
const CODE_TTL = 10 * 60e3;
const ROOM_TTL = 30 * 24 * 3600e3;
const MAX_WAIT = 25; // seconds a phone's long-poll may hang

const hash = (s) => crypto.createHash("sha256").update(String(s)).digest("hex");
const same = (a, b) => typeof a === "string" && typeof b === "string" && a.length === b.length && crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b));
const token = (n = 24) => crypto.randomBytes(n).toString("base64url");

/** Only these fields, cut to size. Anything else the Mac sends is dropped, so chat text can't end up here by mistake. */
export function cleanBoard(b) {
  const lanes = Array.isArray(b?.lanes) ? b.lanes.slice(0, 30) : [];
  return lanes.map((l, i) => ({
    id: String(l?.id ?? i).slice(0, 40),
    name: String(l?.name ?? "Chat").replace(/\s+/g, " ").trim().slice(0, 80) || "Chat",
    service: SERVICES.has(l?.service) ? l.service : "imported",
    state: STATES.has(l?.state) ? l.state : "idle",
    surface: SURFACES.has(l?.surface) ? l.surface : "browser",
    since: Number.isFinite(l?.since) ? Math.round(l.since) : null,
  }));
}

export function createRelay({ store = null, now = () => Date.now() } = {}) {
  // rooms: room -> {macKey (hash), phones: [hash], board: {lanes, at}, code: {hash, until} | null, touched}
  let rooms = new Map();
  if (store) { try { rooms = new Map(Object.entries(JSON.parse(fs.readFileSync(store, "utf8")))); } catch {} }
  let saveTimer = null;
  const save = () => {
    if (!store) return;
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => { try { fs.writeFileSync(store, JSON.stringify(Object.fromEntries(rooms)), { mode: 0o600 }); } catch (e) { console.error("[relay] save:", e.message); } }, 500);
  };
  const waiters = new Map(); // room -> Set(fn)

  // per-IP limits, so nobody can make endless rooms or guess codes
  const hits = new Map();
  const limited = (ip, kind, max, windowMs) => {
    const k = kind + ":" + ip, t = now(), h = (hits.get(k) || []).filter((x) => t - x < windowMs);
    h.push(t); hits.set(k, h);
    return h.length > max;
  };

  const sweep = () => {
    const t = now();
    for (const [id, r] of rooms) { if (t - r.touched > ROOM_TTL) rooms.delete(id); else if (r.code && r.code.until < t) r.code = null; }
    for (const [k, h] of hits) if (!h.some((x) => t - x < 3600e3)) hits.delete(k);
  };

  const auth = (req, room, who) => {
    const r = rooms.get(room); if (!r) return null;
    const m = /^Bearer (\S+)$/.exec(req.headers.authorization || ""); if (!m) return null;
    const h = hash(m[1]);
    if (who === "mac") return same(h, r.macKey) ? r : null;
    return r.phones.some((p) => same(h, p)) ? r : null;
  };

  async function handle(req, res) {
    const url = new URL(req.url, "http://relay");
    const ip = (req.headers["x-forwarded-for"] || "").split(",")[0].trim() || req.socket.remoteAddress || "?";
    const send = (code, obj) => { res.writeHead(code, { "content-type": "application/json", "cache-control": "no-store" }); res.end(JSON.stringify(obj)); };
    const parts = url.pathname.split("/").filter(Boolean); // v1 rooms :room board
    try {
      if (req.method === "GET" && url.pathname === "/health") return send(200, { ok: true });
      if (parts[0] !== "v1") return send(404, { error: "not found" });

      if (req.method === "POST" && url.pathname === "/v1/rooms") {
        if (limited(ip, "room", 10, 3600e3)) return send(429, { error: "too many rooms from here; try later" });
        const room = token(12), macKey = token();
        rooms.set(room, { macKey: hash(macKey), phones: [], board: { lanes: [], at: 0 }, code: null, touched: now() });
        save();
        return send(200, { room, macKey });
      }

      if (req.method === "POST" && url.pathname === "/v1/pair") {
        if (limited(ip, "pair", 10, 10 * 60e3)) return send(429, { error: "too many tries; wait 10 minutes" });
        const b = await body(req);
        const code = String(b.code || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
        if (code.length !== 6) return send(400, { error: "the code is 6 letters and numbers" });
        const h = hash(code), t = now();
        for (const [room, r] of rooms) {
          if (r.code && r.code.until > t && same(h, r.code.hash)) {
            const phoneKey = token();
            r.phones = r.phones.concat(hash(phoneKey)).slice(-5); // at most 5 phones per Mac
            r.code = null; // one use
            r.touched = t;
            save();
            return send(200, { room, phoneKey });
          }
        }
        return send(404, { error: "that code didn't match. Check it on the Mac, or make a new one" });
      }

      if (parts[1] === "rooms" && parts[2]) {
        const room = parts[2], what = parts[3];
        if (what === "board" && req.method === "PUT") {
          const r = auth(req, room, "mac"); if (!r) return send(401, { error: "not this Mac's room" });
          if (limited(room, "put", 120, 60e3)) return send(429, { error: "slow down" });
          const b = await body(req);
          r.board = { lanes: cleanBoard(b), at: now() };
          r.touched = r.board.at;
          save();
          for (const fn of waiters.get(room) || []) fn();
          return send(200, { ok: true, at: r.board.at });
        }
        if (what === "code" && req.method === "POST") {
          const r = auth(req, room, "mac"); if (!r) return send(401, { error: "not this Mac's room" });
          let code = ""; for (const byte of crypto.randomBytes(6)) code += CODE_ALPHABET[byte % CODE_ALPHABET.length];
          r.code = { hash: hash(code), until: now() + CODE_TTL };
          save();
          return send(200, { code, expiresIn: CODE_TTL / 1000 });
        }
        if (what === "phones" && req.method === "DELETE") {
          const r = auth(req, room, "mac"); if (!r) return send(401, { error: "not this Mac's room" });
          r.phones = []; r.code = null; save();
          return send(200, { ok: true });
        }
        if (what === "board" && req.method === "GET") {
          const r = auth(req, room, "phone"); if (!r) return send(401, { error: "this phone isn't paired. Pair it again with a code from the Mac" });
          const since = Number(url.searchParams.get("since")) || 0;
          const wait = Math.min(MAX_WAIT, Math.max(0, Number(url.searchParams.get("wait")) || 0));
          if (!wait || r.board.at > since) return send(200, r.board);
          // long-poll: answer as soon as the Mac sends a new board, or after `wait` seconds with the same one
          let done = false;
          const set = waiters.get(room) || new Set(); waiters.set(room, set);
          const finish = () => { if (done) return; done = true; set.delete(finish); clearTimeout(timer); if (!res.writableEnded) send(200, rooms.get(room)?.board || { lanes: [], at: 0 }); };
          const timer = setTimeout(finish, wait * 1000);
          set.add(finish);
          req.on("close", () => { done = true; set.delete(finish); clearTimeout(timer); });
          return;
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
  const relay = createRelay({ store: process.env.RELAY_STORE || null });
  setInterval(relay.sweep, 60e3).unref();
  http.createServer(relay.handle).listen(PORT, () => console.log(`Derby relay on :${PORT}`));
}
