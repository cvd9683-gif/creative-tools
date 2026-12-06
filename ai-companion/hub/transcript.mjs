/* Claude Code's own transcript (the JSONL file its hooks name in transcript_path), read on this Mac for a handoff file.
   Read-only; nothing leaves the Mac. Each line is {type: "user"|"assistant", message: {content}, isMeta?, isSidechain?}.
   A user line whose content is a string, or text blocks, is a prompt; one made of tool_result blocks is a tool's
   output and is skipped. Assistant text blocks are the reply; tool_use blocks are what it did. Lines that don't
   match are ignored, so a format change leaves gaps, never wrong text. */
import fs from "node:fs";
import path from "node:path";

const MAX_BYTES = 20 * 1024 * 1024; // read at most the last 20 MB of a very long session
const EDITS = new Set(["Edit", "Write", "MultiEdit", "NotebookEdit"]);

const textOf = (content) => (typeof content === "string" ? content : Array.isArray(content) ? content.filter((b) => b && b.type === "text" && typeof b.text === "string").map((b) => b.text).join("\n\n") : "");
// Claude Code's own wrappers (slash commands, local command output, reminders) aren't the person's words
const notWords = (t) => /^\s*<(command-|local-command-|system-reminder|bash-|user-prompt-submit-hook)/.test(t);
const one = (s, n) => { const x = String(s || "").replace(/\s+/g, " ").trim(); return x.length > n ? x.slice(0, n - 1) + "…" : x; };

/** → {turns: [{prompt, reply, did: []}], files: {changed: [], read: []}} or null if the file can't be read. */
export function readTranscript(file, cwd) {
  let raw;
  try {
    const st = fs.statSync(file);
    const fd = fs.openSync(file, "r");
    const from = Math.max(0, st.size - MAX_BYTES);
    const buf = Buffer.alloc(st.size - from);
    fs.readSync(fd, buf, 0, buf.length, from); fs.closeSync(fd);
    raw = buf.toString("utf8");
    if (from) raw = raw.slice(raw.indexOf("\n") + 1);
  } catch { return null; }
  const rel = (f) => { const s = String(f || ""); return cwd && s.startsWith(cwd + "/") ? path.relative(cwd, s) : s; };
  const turns = [], changed = [], read = [];
  const add = (list, f) => { if (f && !list.includes(f)) list.push(f); };
  let cur = null;
  for (const line of raw.split("\n")) {
    if (!line.trim()) continue;
    let e; try { e = JSON.parse(line); } catch { continue; }
    if (!e || e.isSidechain || e.isMeta || !e.message) continue;
    const content = e.message.content;
    if (e.type === "user") {
      if (Array.isArray(content) && content.some((b) => b && b.type === "tool_result")) continue;
      const t = textOf(content).trim();
      if (!t || notWords(t)) continue;
      cur = { prompt: t, reply: "", did: [] }; turns.push(cur);
    } else if (e.type === "assistant" && Array.isArray(content)) {
      if (!cur) { cur = { prompt: "", reply: "", did: [] }; turns.push(cur); }
      for (const b of content) {
        if (!b) continue;
        if (b.type === "text" && typeof b.text === "string" && b.text.trim()) cur.reply = (cur.reply ? cur.reply + "\n\n" : "") + b.text.trim();
        else if (b.type === "tool_use") {
          const i = b.input || {};
          const f = rel(i.file_path || i.notebook_path);
          if (EDITS.has(b.name) && f) { add(changed, f); cur.did.push((b.name === "Write" ? "Wrote " : "Edited ") + "`" + f + "`"); }
          else if (b.name === "Read" && f) add(read, f);
          else if (b.name === "Bash" && (i.description || i.command)) cur.did.push("Ran: " + one(i.description || i.command, 120));
        }
      }
    }
  }
  for (const t of turns) t.did = [...new Set(t.did)].slice(0, 40);
  return { turns, files: { changed: changed.slice(0, 100), read: read.slice(0, 100) } };
}

/* Token counts (Dec 6, receipts): Claude Code saves the API's own usage on each assistant line, message.usage =
   {input_tokens, output_tokens, cache_read_input_tokens, cache_creation_input_tokens}. These are Counted, not guessed.
   One reply can be saved as several lines with the same message id and the same usage, so each id counts once
   (the largest figures seen for it). Reads only lines that carry "usage", and only the bytes added since last time:
   pass the previous result back as `prev`. Nothing leaves the Mac. */
const CHUNK = 8 * 1024 * 1024;
export function readUsage(file, prev) {
  let size;
  try { size = fs.statSync(file).size; } catch { return prev || null; }
  const u = prev && prev.file === file && prev.offset <= size ? prev
    : { file, offset: 0, ids: new Map(), input: 0, output: 0, cacheRead: 0, cacheWrite: 0, calls: 0, lastContext: 0 };
  if (u.offset === size) return u;
  let fd; try { fd = fs.openSync(file, "r"); } catch { return u; }
  let pos = u.offset, done = u.offset; // done: the end of the last whole line read
  const take = (line) => {
    if (!line.includes('"usage"')) return;
    let e; try { e = JSON.parse(line); } catch { return; }
    const m = e && e.type === "assistant" && e.message;
    const us = m && m.usage; if (!us || typeof us !== "object") return;
    const n = (k) => (Number.isFinite(us[k]) && us[k] > 0 ? us[k] : 0);
    const now = { input: n("input_tokens"), output: n("output_tokens"), cacheRead: n("cache_read_input_tokens"), cacheWrite: n("cache_creation_input_tokens") };
    const id = m.id || e.requestId || e.uuid;
    const was = id ? u.ids.get(id) : null;
    if (!was) u.calls++;
    for (const k of Object.keys(now)) { u[k] += Math.max(0, now[k] - (was ? was[k] : 0)); if (was) was[k] = Math.max(was[k], now[k]); }
    if (id && !was) u.ids.set(id, now);
    // how much earlier chat the newest step read: the size the chat had grown to (side helpers don't count)
    if (!e.isSidechain) u.lastContext = now.input + now.cacheRead + now.cacheWrite;
  };
  try {
    let left = Buffer.alloc(0);
    while (pos < size) {
      const buf = Buffer.alloc(Math.min(CHUNK, size - pos));
      const got = fs.readSync(fd, buf, 0, buf.length, pos); if (got <= 0) break;
      pos += got;
      const all = Buffer.concat([left, buf.subarray(0, got)]);
      const cut = all.lastIndexOf(10); // split on whole lines only, so no character is cut in half
      if (cut < 0) { left = all; continue; }
      all.toString("utf8", 0, cut).split("\n").forEach(take);
      left = all.subarray(cut + 1);
      done = pos - left.length;
    }
  } finally { fs.closeSync(fd); }
  // a half-written last line is read again next time
  u.offset = done;
  return u;
}
/** The part of readUsage's result that goes on the chat (no ids, no file). */
export const usageOf = (u) => (u && u.calls ? { input: u.input, output: u.output, cacheRead: u.cacheRead, cacheWrite: u.cacheWrite, calls: u.calls, lastContext: u.lastContext } : null);
