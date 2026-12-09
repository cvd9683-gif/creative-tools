/* Codex sessions, read from the files Codex writes on this Mac (read-only; Derby never writes there).

   Codex saves each session as JSON lines under ~/.codex/sessions (CODEX_HOME if set). From Codex's source
   (codex-rs/protocol/src/protocol.rs, Dec 4 2026): a turn starts with an event of type "task_started" (newer
   builds may write "turn_started"), ends with "task_complete" ("turn_complete") or "turn_aborted", and the
   person's and Codex's messages are "user_message" and "agent_message" with a `message` field. The working
   folder is `cwd`. The exact line wrapper wasn't confirmed from the source, so this looks for the event in the
   usual places ({type, payload: {type}}, {msg: {type}}, or {type}) and ignores anything else.
   First run on Cathy's Mac: `npm run codex-check` prints what it found, so we can see it matches. */
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const START = new Set(["task_started", "turn_started"]);
const END = new Set(["task_complete", "turn_complete", "turn_aborted"]);
const ASK = new Set(["exec_approval_request", "apply_patch_approval_request", "request_permissions", "request_user_input"]);

/** One line of a Codex session file → {kind, cwd?, text?, at?} or null. kind: start | end | ask | user | reply | meta */
export function codexEvent(line) {
  let o; try { o = JSON.parse(line); } catch { return null; }
  if (!o || typeof o !== "object") return null;
  const inner = (o.payload && typeof o.payload === "object" ? o.payload : null) || (o.msg && typeof o.msg === "object" ? o.msg : null) || o;
  const t = String(inner.type || "");
  const at = Date.parse(o.timestamp || inner.timestamp || "") || null;
  const cwd = typeof inner.cwd === "string" ? inner.cwd : null;
  const text = typeof inner.message === "string" ? inner.message : null;
  if (START.has(t)) return { kind: "start", at, cwd };
  if (END.has(t)) return { kind: "end", at, cwd, text: typeof inner.last_agent_message === "string" ? inner.last_agent_message : null };
  if (ASK.has(t)) return { kind: "ask", at };
  if (t === "user_message" && text != null) return { kind: "user", at, text };
  if (t === "agent_message" && text != null) return { kind: "reply", at, text };
  if (cwd) return { kind: "meta", at, cwd };
  return null;
}

/** The session id from a file name like rollout-2026-12-04T10-00-00-<uuid>.jsonl (falls back to the name). */
export const codexIdOf = (file) => (/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/i.exec(path.basename(file)) || [null, path.basename(file, ".jsonl")])[1];

/** Watches the session files changed in the last day. Calls onEvent(id, event, file) for each new line. */
export function createCodexWatcher({ root = process.env.CODEX_HOME ? path.join(process.env.CODEX_HOME, "sessions") : path.join(os.homedir(), ".codex", "sessions"), onEvent, now = () => Date.now(), log = console } = {}) {
  const seen = new Map(); // file -> {size, rest}
  const recent = (dir, depth, out) => {
    let names; try { names = fs.readdirSync(dir, { withFileTypes: true }); } catch { return out; }
    for (const d of names) {
      const p = path.join(dir, d.name);
      if (d.isDirectory() && depth < 4) recent(p, depth + 1, out);
      else if (d.isFile() && d.name.endsWith(".jsonl")) {
        try { const st = fs.statSync(p); if (now() - st.mtimeMs < 24 * 3600e3) out.push([p, st.size]); } catch {}
      }
    }
    return out;
  };
  function poll() {
    if (!fs.existsSync(root)) return 0;
    let n = 0;
    for (const [file, size] of recent(root, 0, [])) {
      const was = seen.get(file) || { size: 0, rest: "" };
      if (size === was.size) continue;
      const from = size < was.size ? 0 : was.size; // a file that shrank was rewritten: read it again
      let chunk = "";
      try {
        const fd = fs.openSync(file, "r");
        const buf = Buffer.alloc(size - from);
        fs.readSync(fd, buf, 0, buf.length, from); fs.closeSync(fd);
        chunk = buf.toString("utf8");
      } catch (e) { log.error("[derby] codex:", e.message); continue; }
      const lines = ((from ? was.rest : "") + chunk).split("\n");
      seen.set(file, { size, rest: lines.pop() });
      const id = codexIdOf(file);
      for (const l of lines) { const ev = l.trim() && codexEvent(l); if (ev) { n++; onEvent(id, ev, file); } }
    }
    return n;
  }
  return { poll, root };
}
