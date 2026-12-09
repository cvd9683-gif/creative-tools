/* Derby hub: one tracker for every place you chat with AI.

   Runs on your own computer only (127.0.0.1). It owns one Derby session and collects chats from:
     - the Chrome extension (claude.ai, chatgpt.com, grok.com tabs)   POST /api/chat, /api/closed
     - Claude Code in the terminal, through its hooks                  POST /api/claude-code
     - the desktop-app helper (later, if the Accessibility check passes) POST /api/chat
   and shows them on one lawn at http://127.0.0.1:47800/ (and in the extension's side panel).

   It also makes handoffs and prompt swaps (POST /api/handoff, /api/suggest) by calling Claude with YOUR key, stored on
   this computer (see api/_lib.js). Only then does chat text leave the computer, and only for the chat you asked about.

   Start it:  node hub/server.mjs        (from ai-companion/)
   State is saved to ~/.derby/session.json. */
import http from "node:http";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import crypto from "node:crypto";
import { Session, emptyState } from "../extension/shared/session.js";
import { createProjects } from "./projects.mjs";
import { createPhoneLink } from "./relay.mjs";
import { createCodexWatcher } from "./codex.mjs";
import { readTranscript, readUsage, usageOf } from "./transcript.mjs";
import { handoffDoc, handoffFileName, handoffFieldsFrom } from "../extension/shared/model.js";
import { execFile } from "node:child_process";
const madeFiles = new Set(); // handoff files saved this run: the only ones Show in Finder opens

const PORT = Number(process.env.DERBY_PORT) || 47800;
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const STORE = process.env.DERBY_STATE || path.join(os.homedir(), ".derby", "session.json");

// ---------- state ----------
function load() {
  try { return JSON.parse(fs.readFileSync(STORE, "utf8")); } catch (e) { return null; }
}
let saveTimer = null;
function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    try { fs.mkdirSync(path.dirname(STORE), { recursive: true }); fs.writeFileSync(STORE, JSON.stringify(session.s)); }
    catch (e) { console.error("[derby] couldn't save:", e.message); }
  }, 300);
}
// what the hub has heard from each source, for the status line on the Derby page (no chat text)
const sources = { browser: null, claudeCode: null };
const clients = new Set();
const projects = createProjects(path.join(path.dirname(STORE), "projects.json"));
// each lane carries its project's name and last handoff, so the lane can say "Last time: …" and offer it
const withProject = (l) => { const p = projects.of(l.key || l.id); return p ? Object.assign({}, l, { project: { id: p.id, name: p.name, last: p.handoffs.at(-1) || null } }) : l; };
const snapshot = () => JSON.stringify({
  state: Object.assign({}, session.s, { lanes: session.s.lanes.map(withProject), ended: Object.fromEntries(Object.entries(session.s.ended).map(([k, l]) => [k, withProject(l)])) }),
  count: session.count, sources, projects: projects.list(), settings: projects.settings,
});
function broadcast() {
  const data = "data: " + snapshot() + "\n\n";
  for (const res of clients) res.write(data);
}
// the phone: relay and ntfy, both off until turned on from the Mac (hub/relay.mjs). Sends no chat text.
const phone = createPhoneLink({ file: process.env.DERBY_PHONE || path.join(path.dirname(STORE), "phone.json"), getLanes: () => session.s.lanes, onCloud: (list) => cloudSessions(list) });

/* Cloud Claude Code sessions, from the relay (hub/claude-code-cloud-hook.mjs posts them there). Each becomes a row
   like a Terminal chat, named after its folder and number ("creative-tools · cloud 1"), never its text. A session
   that leaves the list (it ended, or wasn't heard from for 6 hours) ends quietly, like a closed tab. */
const cloudNum = new Map(); // key -> number, in the order sessions first appear
function cloudSessions(list) {
  if (typeof session === "undefined") return setTimeout(() => cloudSessions(list), 0);
  const ids = new Set();
  for (const c of list) {
    if (!c || typeof c.id !== "string") continue;
    const key = "cloud:" + c.id; ids.add(key);
    if (!cloudNum.has(key)) cloudNum.set(key, cloudNum.size + 1);
    const title = String(c.name || "Cloud session") + " · cloud " + cloudNum.get(key);
    const state = c.state === "working" ? "working" : c.state === "your_turn" ? "done" : "idle";
    // the hook only reports after a message was sent, so a new cloud session joins the lawn at once
    const fresh = !session.s.lanes.some((l) => l.key === key);
    if (fresh) { const l0 = session.updateChat(key, { service: "claude", title, userMessageCount: 0 }); if (l0) l0.surface = "cloud"; }
    // a session first seen while already waiting (hub just started, or it finished between polls) is your turn
    if (fresh && state === "done") session.updateChat(key, { title, state: "working" });
    session.updateChat(key, { title, userMessageCount: c.prompts || 0, state, steps: c.step ? [c.step] : undefined, tabFocused: false });
  }
  for (const l of session.s.lanes.filter((l) => l.key?.startsWith("cloud:") && !ids.has(l.key))) session.end(l.id, { tabClosed: true });
}
const session = new Session(load() || emptyState(), { onChange: () => { save(); broadcast(); phone.changed(); } });
// 4 am: put the day away (also catches a saved session from an earlier day, e.g. old receipts from last week)
session.rollover();
setInterval(() => session.rollover(), 5 * 60e3).unref();

// ---------- Claude Code (hooks) ----------
// Hook input fields are documented at code.claude.com/docs/en/hooks. One lane per Claude Code session_id.
import { stepFor } from "./steps.mjs";

/* Claude Code's newer to-do tools (TaskCreate / TaskUpdate, v2.1): one task per call instead of the whole list.
   TaskCreate {subject, description, activeForm?} adds a pending task; TaskUpdate {taskId, status?, subject?,
   activeForm?} changes one. Task ids count up from 1 in a session, so a task without an id in the tool's reply gets
   the next number. Only applied on PostToolUse, so nothing counts twice. */
function applyTask(todos, tool, input, response) {
  const list = Array.isArray(todos) ? todos.map((t) => Object.assign({}, t)) : [];
  const i = input || {};
  if (tool === "TaskCreate") {
    const r = response && typeof response === "object" ? response : {};
    const id = String(r.task?.id ?? r.taskId ?? r.id ?? (list.length + 1));
    if (list.some((t) => t.id === id)) return list;
    list.push({ id, content: String(i.subject || i.description || "Task").slice(0, 200), status: "pending", activeForm: i.activeForm ? String(i.activeForm).slice(0, 200) : undefined });
    return list.slice(-30);
  }
  if (tool === "TaskUpdate") {
    const t = list.find((x) => x.id === String(i.taskId));
    if (!t) return list;
    if (i.status === "deleted") return list.filter((x) => x !== t);
    if (STATUSES.includes(i.status)) t.status = i.status;
    if (i.subject) t.content = String(i.subject).slice(0, 200);
    if (i.activeForm) t.activeForm = String(i.activeForm).slice(0, 200);
  }
  return list;
}

const STATUSES = ["pending", "in_progress", "completed"];
const cleanTodos = (list) => list.slice(0, 30).map((t) => ({ content: String(t?.content ?? "").slice(0, 200), status: STATUSES.includes(t?.status) ? t.status : "pending", activeForm: t?.activeForm ? String(t.activeForm).slice(0, 200) : undefined }));
/** Plan updates. Item numbers count from 1 (the payloads seen say "numbers"; unchecked against docs, see TESTING.md). */
function applyPlan(todos, input) {
  const i = input || {};
  if (Array.isArray(i.items)) return cleanTodos(i.items);
  if (!Array.isArray(todos) || !todos.length) return todos;
  const list = todos.map((t) => Object.assign({}, t));
  const at = (n) => (Number.isInteger(n) && n >= 1 && n <= list.length ? list[n - 1] : null);
  for (const n of Array.isArray(i.done) ? i.done : []) { const t = at(n); if (t) t.status = "completed"; }
  if (i.advance) {
    const cur = list.findIndex((t) => t.status === "in_progress");
    if (cur >= 0) list[cur].status = "completed";
    const next = list.find((t) => t.status === "pending");
    if (next) next.status = "in_progress";
  }
  if (i.start != null) {
    const t = at(i.start);
    if (t) { list.forEach((x) => { if (x.status === "in_progress") x.status = "pending"; }); t.status = "in_progress"; }
  }
  return list;
}

/** A chat's name (Cathy, Dec 4: three Terminals all said "creative-tools"): Claude Code's own title if it sends one,
    else the first words of the first thing you asked, else the folder. The folder is the chat's project either way. */
function chatName(own, firstPrompt, cwd, fallback) {
  if (own) return String(own).slice(0, 60);
  const words = String(firstPrompt || "").replace(/\s+/g, " ").trim().replace(/^[\/#>*-]+\s*/, "");
  if (words) { const cut = words.length > 40 ? words.slice(0, 40).replace(/\s+\S*$/, "") + "…" : words; return cut.replace(/[.?!:,;]+$/, ""); }
  return cwd ? path.basename(cwd) : fallback;
}

// Claude Code's own token counts for the receipt (Dec 6), read from its transcript after each reply. Only new bytes are
// read each time; the per-reply ids stay here, the totals go on the chat.
const usageRead = new Map();
function countUsage(lane) {
  if (!lane || !lane.transcriptPath) return;
  const u = readUsage(lane.transcriptPath, usageRead.get(lane.transcriptPath));
  if (!u) return;
  usageRead.set(lane.transcriptPath, u);
  const out = usageOf(u); if (out) lane.usage = out;
}

// Claude Code in the Claude app puts its own notes in front of what you typed (Cathy, Dec 6: a receipt titled
// "<system-reminder> The user started this…"). They aren't your words: they leave the name, the turns and the tips.
const ownWords = (t) => String(t || "").replace(/<(system-reminder|command-[\w-]+|local-command-[\w-]+|user-prompt-submit-hook)>[\s\S]*?<\/\1>/g, "").trim();

function claudeCode(p) {
  if (!p || typeof p.session_id !== "string" || !p.hook_event_name) return { ok: false, error: "not a Claude Code hook payload" };
  if (typeof p.prompt === "string") p = Object.assign({}, p, { prompt: ownWords(p.prompt) });
  const key = "claude-code:" + p.session_id;
  const known = session.s.lanes.find((l) => l.key === "claude-code:" + p.session_id);
  const first = (known?.turns?.[0]?.prompt) || (p.hook_event_name === "UserPromptSubmit" ? p.prompt : "");
  const title = chatName(p.session_title, first, p.cwd, "Claude Code");
  const fromPrompt = !p.session_title && !!first;
  let lane = session.s.lanes.find((l) => l.key === key);
  const ensure = () => {
    if (!lane) {
      lane = session.updateChat(key, { service: "claude", title, userMessageCount: 0, state: "idle" });
      lane.surface = "terminal";
      lane.cwd = p.cwd;
      projects.forFolder(key, p.cwd);
    }
    // the Terminal tab it runs in (from the hook), for Open
    lane.namedFromPrompt = fromPrompt; // the phone never gets these names (hub/relay.mjs)
    if (typeof p.derby_tty === "string" && /^\/dev\/ttys?\d+$/.test(p.derby_tty)) lane.tty = p.derby_tty;
    if (typeof p.derby_term === "string" && p.derby_term) lane.term = p.derby_term.slice(0, 40);
    // Claude Code's own transcript on this Mac, read only when you make a handoff file (hub/transcript.mjs)
    if (typeof p.transcript_path === "string" && p.transcript_path.endsWith(".jsonl")) lane.transcriptPath = p.transcript_path;
    return lane;
  };
  const totals = (turns) => ({ promptChars: turns.reduce((n, t) => n + t.prompt.length, 0), replyChars: turns.reduce((n, t) => n + t.reply.length, 0) });

  switch (p.hook_event_name) {
    case "SessionStart":
      ensure();
      break;
    case "UserPromptSubmit": {
      ensure();
      const turns = (lane.turns || []).concat([{ prompt: String(p.prompt || ""), reply: "" }]);
      session.updateChat(key, Object.assign({ title, state: "working", turns, userMessageCount: turns.length, lastPrompt: turns[turns.length - 1].prompt, lastPromptIndex: turns.length, steps: [], tabFocused: false }, totals(turns)));
      break;
    }
    case "PreToolUse":
    case "PostToolUse": {
      ensure();
      // Claude's to-do list. TodoWrite's input isn't in the hooks docs; this matches {todos: [{content, status, activeForm}]}
      // and ignores anything else. Check against a real payload (TESTING.md).
      const todos = p.tool_name === "TodoWrite" && Array.isArray(p.tool_input?.todos) ? p.tool_input.todos : null;
      if (todos) lane.todos = cleanTodos(todos);
      // The plan tool Cathy's Claude Code uses (mcp__ccd_turn__update_plan, seen in her transcripts by the Mac session):
      // a full list {items: [{content, status}]}, or short updates {start, done: [n]} / {advance: true} that change the
      // list sent earlier. Only applied once (PostToolUse) so an update isn't counted twice.
      if (p.hook_event_name === "PostToolUse" && /(^|__)update_plan$/.test(p.tool_name || "")) lane.todos = applyPlan(lane.todos, p.tool_input);
      if (p.hook_event_name === "PostToolUse" && (p.tool_name === "TaskCreate" || p.tool_name === "TaskUpdate")) lane.todos = applyTask(lane.todos, p.tool_name, p.tool_input, p.tool_response);
      if (p.hook_event_name === "PostToolUse") settleFor(key, null); // a tool ran, so any prompt was answered in Terminal
      const steps = (lane.steps || []).map((s) => s.label);
      const label = stepFor(p.tool_name);
      if (steps[steps.length - 1] !== label) steps.push(label);
      // after a permission prompt, tool use means Claude is working again
      session.updateChat(key, { state: "working", steps: steps.slice(-6), tabFocused: false });
      break;
    }
    case "Notification":
      // "Claude needs your permission" / waiting for input: it's your turn
      if (lane) session.updateChat(key, { state: "done", tabFocused: false });
      break;
    case "Stop":
    case "StopFailure": {
      ensure();
      settleFor(key, null);
      const turns = (lane.turns || []).slice();
      if (turns.length && p.last_assistant_message) turns[turns.length - 1] = { prompt: turns[turns.length - 1].prompt, reply: String(p.last_assistant_message) };
      countUsage(lane);
      session.updateChat(key, Object.assign({ state: "done", turns, tabFocused: false }, totals(turns)));
      break;
    }
    case "SessionEnd":
      settleFor(key, null);
      if (lane) { countUsage(lane); session.end(lane.id, { tabClosed: true }); }
      break;
    default:
      return { ok: true, ignored: p.hook_event_name };
  }
  return { ok: true };
}

// ---------- Codex (hub/codex.mjs reads the session files Codex writes; read-only) ----------
// Same rules as Claude Code: a row appears once you send a message, works until the turn ends, then it's your turn.
// On start the hub skips old history: only sessions that are mid-turn right now get a row.
function codex(id, ev, primed) {
  const key = "codex:" + id;
  let lane = session.s.lanes.find((l) => l.key === key);
  const at = codexCwd.get(id);
  if (ev.cwd) codexCwd.set(id, ev.cwd);
  const cwd = ev.cwd || at;
  const title = chatName(null, (lane?.turns?.[0]?.prompt) || (ev.kind === "user" ? ev.text : ""), cwd, "Codex");
  if (lane) lane.namedFromPrompt = title !== (cwd ? path.basename(cwd) : "Codex");
  const totals = (turns) => ({ promptChars: turns.reduce((n, t) => n + t.prompt.length, 0), replyChars: turns.reduce((n, t) => n + t.reply.length, 0) });
  if (!primed) { codexLast.set(id, ev.kind); return; }
  const ensure = () => {
    if (!lane) {
      lane = session.updateChat(key, { service: "codex", title, userMessageCount: 0, state: "idle" });
      lane.surface = "terminal";
      lane.cwd = cwd;
      if (cwd) projects.forFolder(key, cwd);
    }
    return lane;
  };
  switch (ev.kind) {
    case "user": {
      ensure();
      const turns = (lane.turns || []).concat([{ prompt: String(ev.text || ""), reply: "" }]);
      session.updateChat(key, Object.assign({ title, state: "working", turns, userMessageCount: turns.length, lastPrompt: turns[turns.length - 1].prompt, lastPromptIndex: turns.length, steps: [], tabFocused: false }, totals(turns)));
      break;
    }
    case "start": if (lane) session.updateChat(key, { state: "working", tabFocused: false }); break;
    case "reply": {
      if (!lane) break;
      const turns = (lane.turns || []).slice();
      if (turns.length) turns[turns.length - 1] = { prompt: turns[turns.length - 1].prompt, reply: (turns[turns.length - 1].reply ? turns[turns.length - 1].reply + "\n\n" : "") + ev.text };
      session.updateChat(key, Object.assign({ turns }, totals(turns)));
      break;
    }
    case "ask": if (lane) session.updateChat(key, { state: "done", steps: (lane.steps || []).concat("Waiting for your OK in Terminal").slice(-6), tabFocused: false }); break;
    case "end": if (lane) session.updateChat(key, { state: "done", tabFocused: false }); break;
  }
}
const codexCwd = new Map(), codexLast = new Map();
const codexWatch = createCodexWatcher({ onEvent: (id, ev) => codex(id, ev, codexPrimed) });
let codexPrimed = false;
try { codexWatch.poll(); } catch (e) { console.error("[derby] codex:", e.message); }
// sessions mid-turn when the hub started: give them a row now
for (const [id, kind] of codexLast) if (kind === "user" || kind === "start") codex(id, { kind: "user", text: "" }, true);
codexPrimed = true;
setInterval(() => { try { codexWatch.poll(); } catch (e) { console.error("[derby] codex:", e.message); } }, 2000).unref();

// ---------- Allow / Deny from the Mac app (Claude Code's PermissionRequest hook) ----------
// hub/claude-code-permission.mjs posts the request and waits. The lane shows it (lane.permission) until the Mac app
// answers, Cathy answers in Terminal (next PostToolUse / Stop), or the wait runs out; then the hook gets
// {decision: "allow" | "deny" | null}. null means "no answer": the hook prints nothing and Claude Code asks in Terminal.
// Only the Mac app can answer: it proves itself with a secret the hub writes to ~/.derby/mac-token (readable only by you).
// Never sent to the relay or the phone.
const PERMISSION_WAIT = Number(process.env.DERBY_PERMISSION_WAIT_MS) || 110_000; // the hook's own timeout is 120 s
const MAC_TOKEN = crypto.randomBytes(24).toString("hex");
const TOKEN_FILE = path.join(path.dirname(STORE), "mac-token");
try { fs.mkdirSync(path.dirname(TOKEN_FILE), { recursive: true, mode: 0o700 }); fs.writeFileSync(TOKEN_FILE, MAC_TOKEN + "\n", { mode: 0o600 }); fs.chmodSync(TOKEN_FILE, 0o600); }
catch (e) { console.error("[derby] couldn't write the Mac app's token; Allow / Deny won't work:", e.message); }
const pending = new Map(); // id -> {key, res, timer}

function detailOf(input) {
  const i = input || {};
  const d = typeof i.command === "string" ? i.command : [i.file_path, i.notebook_path, i.path, i.url, i.pattern].find((x) => typeof x === "string");
  return d ? d.slice(0, 500) : null; // the command or the file path, never file contents
}
/* Every choice Terminal shows, in Terminal's order (Dec 6, Cathy: "every choice should be shown"; people looking at
   Derby won't know Terminal has more). Claude Code sends permission_suggestions with no labels, so Derby words them:
   - addRules / addDirectories (allow): "Always allow <rule> in this project"
   - setMode acceptEdits: "Allow all edits in this chat"
   - "Yes, and switch to auto mode" has no suggestion entry; Terminal offers it, so Derby does too (setMode auto, this chat)
   Then Deny, and Terminal itself for "No, and tell Claude what to do differently". */
const HOME = process.env.HOME || "";
function choicesOf(p) {
  const list = (Array.isArray(p.permission_suggestions) ? p.permission_suggestions : []).filter((s) => s && typeof s === "object");
  const choices = [{ id: "allow", label: "Allow", updates: null }];
  const rules = list.filter((s) => (s.type === "addRules" && s.behavior === "allow" && Array.isArray(s.rules) && s.rules.length) || (s.type === "addDirectories" && Array.isArray(s.directories) && s.directories.length));
  if (rules.length) {
    const short = (d) => (HOME && String(d).startsWith(HOME) ? "~" + String(d).slice(HOME.length) : String(d));
    const what = rules.flatMap((s) => s.type === "addRules"
      ? s.rules.map((r) => (r && r.ruleContent ? String(r.ruleContent) : "every " + String((r && r.toolName) || "tool") + " step"))
      : s.directories.map((d) => "access to " + short(d)));
    const where = rules.every((s) => s.destination === "session") ? " for this chat" : rules.some((s) => s.destination === "userSettings") ? " everywhere" : " in this project";
    choices.push({ id: "always", label: ("Always allow " + what.join(", ")).slice(0, 200) + where, updates: rules });
  }
  const edits = list.find((s) => s.type === "setMode" && s.mode === "acceptEdits");
  if (edits) choices.push({ id: "edits", label: "Allow all edits in this chat", updates: [edits] });
  if (p.permission_mode !== "plan") choices.push({ id: "auto", label: "Allow, and switch to auto mode", updates: [{ type: "setMode", mode: "auto", destination: "session" }] });
  choices.push({ id: "deny", label: "Deny", updates: null });
  return choices;
}

/* The plain-English line Terminal shows above a command (Dec 6, Cathy). Claude writes one for Bash (tool_input.description);
   other tools get Derby's own short wording. */
const PLAIN = { Edit: "Change a file", MultiEdit: "Change a file", Write: "Create or replace a file", NotebookEdit: "Change a notebook",
  Read: "Read a file", WebFetch: "Read a web page", WebSearch: "Search the web", Glob: "Look for files", Grep: "Search inside files" };
function plainOf(tool, input) {
  const d = input && typeof input.description === "string" ? input.description.trim() : "";
  if (d) return d.slice(0, 200);
  if (PLAIN[tool]) return PLAIN[tool];
  return typeof tool === "string" && tool.startsWith("mcp__") ? "Use " + tool.split("__")[1] : null;
}
function askPermission(p, res) {
  if (!p || typeof p.session_id !== "string") return json(res, 400, { error: "not a Claude Code hook payload" });
  const key = "claude-code:" + p.session_id;
  if (!session.s.lanes.find((l) => l.key === key)) claudeCode(Object.assign({}, p, { hook_event_name: "SessionStart" }));
  const lane = session.s.lanes.find((l) => l.key === key);
  const id = crypto.randomUUID();
  const timer = setTimeout(() => settle(id, null), PERMISSION_WAIT);
  const choices = choicesOf(p);
  pending.set(id, { key, res, timer, choices });
  res.on("close", () => settle(id, null)); // the hook gave up (Claude Code moved on)
  lane.permission = { id, tool: p.tool_name ? String(p.tool_name).slice(0, 80) : null, detail: detailOf(p.tool_input), what: plainOf(p.tool_name, p.tool_input), choices: choices.map(({ id, label }) => ({ id, label })) };
  lane.state = "your_turn";
  session.emit();
}
function settle(id, decision) {
  const w = pending.get(id);
  if (!w) return false;
  pending.delete(id);
  clearTimeout(w.timer);
  const lane = session.s.lanes.find((l) => l.key === w.key);
  if (lane && lane.permission && lane.permission.id === id) {
    delete lane.permission;
    if (decision) lane.state = "working"; // allowed: the tool runs; denied: Claude carries on without it
    session.emit();
  }
  // a choice id (allow, always, edits, auto, deny) or null (Terminal). One this prompt didn't offer counts as plain Allow.
  let out = { decision: null };
  if (decision === "deny") out = { decision: "deny" };
  else if (decision) { const c = (w.choices || []).find((x) => x.id === decision); out = c && c.updates ? { decision: "allow", updatedPermissions: c.updates } : { decision: "allow" }; }
  if (!w.res.writableEnded) json(w.res, 200, out);
  return true;
}
const settleFor = (key, decision) => { for (const [id, w] of pending) if (w.key === key) settle(id, decision); };
const isMac = (req) => !req.headers.origin && typeof req.headers["x-derby-mac"] === "string" && req.headers["x-derby-mac"].length === MAC_TOKEN.length && crypto.timingSafeEqual(Buffer.from(req.headers["x-derby-mac"]), Buffer.from(MAC_TOKEN));

// ---------- HTTP ----------
const SESSION_ACTIONS = new Set(["receiptLater", "clearReady", "seen", "rename", "end", "undo", "print", "setReceipt", "rate", "receiptDone", "endSession", "toggleMute", "setBadge", "clear", "addLane"]);
const TYPES = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".mjs": "text/javascript", ".css": "text/css", ".woff2": "font/woff2", ".png": "image/png", ".svg": "image/svg+xml" };
const STATIC_DIRS = ["/extension/shared/", "/hub/page/"];

// Only this computer, and only pages it trusts: blocks other websites from reading your chats (CORS) or
// reaching the hub through a look-alike hostname (DNS rebinding).
const okHost = (h) => h === `127.0.0.1:${PORT}` || h === `localhost:${PORT}`;
const okOrigin = (o) => !o || o.startsWith("chrome-extension://") || o === `http://127.0.0.1:${PORT}` || o === `http://localhost:${PORT}`;

function body(req) {
  return new Promise((resolve, reject) => {
    let n = 0; const chunks = [];
    req.on("data", (c) => { n += c.length; if (n > 2_000_000) { reject(new Error("too large")); req.destroy(); } else chunks.push(c); });
    req.on("end", () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString("utf8") || "{}")); } catch (e) { reject(new Error("bad JSON")); } });
  });
}
// ---------- handoffs and prompt swaps (Claude API, your key) ----------
// Loaded on first use, so the hub still starts without `npm install`. At most 2 calls at once, so nothing can run up a bill.
let inFlight = 0;
async function claudeCall(route, b, res) {
  let lib, make;
  try {
    lib = await import("../api/_lib.js");
    make = route === "/api/handoff" ? (await import("../api/handoff.js")).makeHandoff : (await import("../api/suggest.js")).makeSuggest;
  } catch (e) {
    return json(res, 503, { error: "not_configured", message: "Run npm install in ai-companion first." });
  }
  if (inFlight >= 2) return json(res, 429, { error: "busy", message: "Derby is already making one. Try again in a moment." });
  inFlight++;
  try { json(res, 200, await make(lib.parseChat(b))); }
  catch (e) { json(res, e.status || 500, { error: e.code || "failed", message: e.message || "Something went wrong." }); }
  finally { inFlight--; }
}

const json = (res, code, obj) => { res.writeHead(code, { "content-type": "application/json", "cache-control": "no-store" }); res.end(JSON.stringify(obj)); };

const server = http.createServer(async (req, res) => {
  const origin = req.headers.origin;
  if (!okHost(req.headers.host) || !okOrigin(origin)) { res.writeHead(403); return res.end("Derby hub: not allowed"); }
  if (origin && origin.startsWith("chrome-extension://")) {
    res.setHeader("access-control-allow-origin", origin);
    res.setHeader("access-control-allow-headers", "content-type");
    res.setHeader("access-control-allow-methods", "GET, POST");
  }
  if (req.method === "OPTIONS") { res.writeHead(204); return res.end(); }
  const url = new URL(req.url, `http://127.0.0.1:${PORT}`);

  try {
    if (req.method === "GET" && url.pathname === "/api/writer") {
      try { return json(res, 200, { writer: await (await import("../api/_lib.js")).writer() }); }
      catch { return json(res, 200, { writer: null }); }
    }
    if (req.method === "GET" && url.pathname === "/api/phone") {
      if (!isMac(req)) return json(res, 403, { error: "only the Derby Mac app" });
      return json(res, 200, phone.status());
    }
    if (req.method === "GET" && url.pathname === "/api/state") return json(res, 200, JSON.parse(snapshot()));
    if (req.method === "GET" && url.pathname === "/api/events") {
      res.writeHead(200, { "content-type": "text/event-stream", "cache-control": "no-store", connection: "keep-alive" });
      res.write("data: " + snapshot() + "\n\n");
      clients.add(res);
      const ping = setInterval(() => res.write(": ping\n\n"), 20000);
      req.on("close", () => { clients.delete(res); clearInterval(ping); });
      return;
    }
    if (req.method === "POST") {
      if (!(req.headers["content-type"] || "").startsWith("application/json")) return json(res, 415, { error: "send JSON" });
      const b = await body(req);
      if (url.pathname === "/api/claude-code") { sources.claudeCode = { at: Date.now(), event: b.hook_event_name }; const r = claudeCode(b); broadcast(); return json(res, 200, r); }
      if (url.pathname === "/api/hello") {
        const f = b.found || {};
        sources.browser = { at: Date.now(), site: String(b.site || ""), host: String(b.host || ""), onChat: !!b.onChat, found: { users: +f.users || 0, replies: +f.replies || 0, working: !!f.working } };
        // page structure when no messages were found (labels and counts only, capped): keep the latest per site
        if (b.probe && typeof b.probe === "object") {
          const clip = (v, d = 0) => typeof v === "string" ? v.slice(0, 40) : typeof v === "number" ? v
            : Array.isArray(v) ? v.slice(0, 60).map((x) => clip(x, d + 1)) : v && typeof v === "object" && d < 3 ? Object.fromEntries(Object.entries(v).slice(0, 20).map(([k, x]) => [String(k).slice(0, 40), clip(x, d + 1)])) : null;
          sources.probes = Object.assign({}, sources.probes, { [sources.browser.site]: Object.assign({ at: Date.now() }, clip(b.probe)) });
        }
        broadcast();
        return json(res, 200, { ok: true });
      }
      if (url.pathname === "/api/chat") {
        if (typeof b.key !== "string" || !b.update) return json(res, 400, { error: "need key and update" });
        sources.browser = Object.assign({}, sources.browser, { at: Date.now(), lastChat: Date.now() });
        const u = Object.assign({}, b.update);
        const lane = session.updateChat(b.key, u);
        if (lane && b.surface) lane.surface = b.surface;
        if (lane && u.tabFocused && lane.state === "your_turn") session.seen(lane.id);
        return json(res, 200, { ok: true });
      }
      if (url.pathname === "/api/closed") {
        const keys = Array.isArray(b.keys) ? b.keys : [];
        session.s.lanes.filter((l) => keys.includes(l.key)).forEach((l) => session.end(l.id, { tabClosed: true }));
        return json(res, 200, { ok: true });
      }
      if (url.pathname === "/api/claude-code-permission") {
        if (origin) return json(res, 403, { error: "hooks only" });
        sources.claudeCode = { at: Date.now(), event: "PermissionRequest" };
        return askPermission(b, res);
      }
      if (url.pathname === "/api/permission") {
        if (!isMac(req)) return json(res, 403, { error: "only the Derby Mac app can answer permissions" });
        const decision = { allow: "allow", always: "always", edits: "edits", auto: "auto", deny: "deny", terminal: null }[b.decision];
        if (decision === undefined || typeof b.id !== "string") return json(res, 400, { error: "need id and decision: allow, always, edits, auto, deny or terminal" });
        return json(res, settle(b.id, decision) ? 200 : 404, { ok: true });
      }
      if (url.pathname === "/api/phone") {
        // Mac app only (same token as Allow / Deny): pairing hands out access to the board
        if (!isMac(req)) return json(res, 403, { error: "only the Derby Mac app" });
        try {
          if (b.action === "connect") return json(res, 200, await phone.connect(String(b.url || "")));
          if (b.action === "code") return json(res, 200, await phone.code());
          if (b.action === "unpair") return json(res, 200, await phone.unpairPhones());
          if (b.action === "disconnect") return json(res, 200, phone.disconnect());
          if (b.action === "ntfy") return json(res, 200, phone.ntfy(!!b.on, typeof b.server === "string" && /^https:\/\//.test(b.server) ? b.server : undefined));
          if (b.action === "hideNames") return json(res, 200, phone.hideNames(!!b.on));
          if (b.action === "cloudKey") return json(res, 200, await phone.cloudKey());
          if (b.action === "cloudOff") return json(res, 200, phone.cloudOff());
        } catch (e) { return json(res, e.status && e.status < 500 ? e.status : 502, { error: e.message }); }
        return json(res, 400, { error: "action: connect, code, unpair, disconnect, ntfy or hideNames" });
      }
      if (url.pathname === "/api/projects") {
        const laneFor = (id) => session.lane(id);
        const keyOf = (id) => { const l = laneFor(id); return l ? l.key || l.id : null; };
        let out = null;
        if (b.action === "assign" && keyOf(b.laneId)) out = projects.assign(keyOf(b.laneId), { projectId: b.projectId, name: b.name });
        else if (b.action === "note") out = projects.setNote(b.projectId, b.note);
        else if (b.action === "rename") out = projects.rename(b.projectId, b.name);
        else if (b.action === "saveHandoff" && laneFor(b.laneId)) {
          const l = laneFor(b.laneId);
          const p = b.projectId || b.name ? projects.assign(l.key || l.id, { projectId: b.projectId, name: b.name }) : projects.of(l.key || l.id);
          if (p) out = projects.saveHandoff(p.id, { handoffId: b.handoffId, fields: b.fields, task: l.task, service: l.service, chatUrl: l.chatUrl });
        }
        else if (b.action === "setting") out = projects.setSetting(b.key, b.value);
        if (!out) return json(res, 400, { error: "unknown project action, or no such chat or project" });
        broadcast();
        return json(res, 200, { ok: true, result: out, projects: projects.list(), settings: projects.settings });
      }
      // Make a handoff (Cathy, Dec 4): a .md file in Downloads right away, copied from the chat, nothing sent anywhere.
      // It's also kept as the project's last handoff, so the next chat there can start with it.
      if (url.pathname === "/api/handoff-file") {
        const l = session.lane(b.laneId);
        if (!l) return json(res, 404, { error: "no such chat" });
        const t = l.transcriptPath ? readTranscript(l.transcriptPath, l.cwd) : null;
        const turns = t && t.turns.length ? t.turns : l.turns || [], files = t ? t.files : null;
        const text = handoffDoc(l, { turns, files });
        const name = handoffFileName(l);
        // First call: the preview, and it becomes the project's last handoff. {save: true}: Download writes the file.
        if (b.save !== true) {
          const p = projects.of(l.key || l.id);
          if (p) projects.saveHandoff(p.id, { fields: handoffFieldsFrom(l, { turns, files }), markdown: text, task: l.task, service: l.service, chatUrl: l.chatUrl });
          broadcast();
          return json(res, 200, { ok: true, name, text, project: p ? p.name : null });
        }
        const dir = process.env.DERBY_DOWNLOADS || path.join(os.homedir(), "Downloads");
        let file = path.join(dir, name);
        for (let n = 2; fs.existsSync(file) && n < 100; n++) file = path.join(dir, name.replace(/\.md$/, "-" + n + ".md"));
        try { fs.mkdirSync(dir, { recursive: true }); fs.writeFileSync(file, text); }
        catch (e) { return json(res, 500, { error: "Couldn't save to " + dir + ": " + e.message }); }
        madeFiles.add(file);
        return json(res, 200, { ok: true, path: file, name: path.basename(file), folder: dir === path.join(os.homedir(), "Downloads") ? "Downloads" : dir, text });
      }
      if (url.pathname === "/api/reveal") {
        if (!madeFiles.has(b.path)) return json(res, 400, { error: "only a handoff file Derby just saved" });
        if (process.platform === "darwin") execFile("open", ["-R", b.path], () => {});
        return json(res, 200, { ok: true });
      }
      if (url.pathname === "/api/claude-code-context") {
        if (origin) return json(res, 403, { error: "hooks only" });
        return json(res, 200, { text: projects.contextFor(typeof b.cwd === "string" ? b.cwd : "") });
      }
      if (url.pathname === "/api/handoff" || url.pathname === "/api/suggest") return claudeCall(url.pathname, b, res);
      if (url.pathname === "/api/do") {
        if (!SESSION_ACTIONS.has(b.action)) return json(res, 400, { error: "unknown action" });
        const out = session[b.action](...(Array.isArray(b.args) ? b.args : []));
        return json(res, 200, { ok: true, lane: out && out.id ? out : undefined, state: session.s, count: session.count });
      }
      return json(res, 404, { error: "not found" });
    }
    if (req.method === "GET") {
      let p = url.pathname === "/" ? "/hub/page/index.html" : decodeURIComponent(url.pathname);
      const file = path.resolve(ROOT, "." + p);
      if (!STATIC_DIRS.some((d) => file.startsWith(path.join(ROOT, d)))) return json(res, 404, { error: "not found" });
      return fs.readFile(file, (err, data) => {
        if (err) return json(res, 404, { error: "not found" });
        res.writeHead(200, { "content-type": TYPES[path.extname(file)] || "application/octet-stream", "cache-control": "no-store" });
        res.end(data);
      });
    }
    json(res, 405, { error: "method not allowed" });
  } catch (e) {
    json(res, 400, { error: e.message });
  }
});

server.on("error", (e) => {
  if (e.code === "EADDRINUSE") console.error(`[derby] Port ${PORT} is busy. Is the hub already running? Set DERBY_PORT to use another port.`);
  else console.error("[derby]", e.message);
  process.exit(1);
});
server.listen(PORT, "127.0.0.1", () => {
  console.log(`Derby hub: http://127.0.0.1:${PORT}/`);
  console.log(`Saving to ${STORE}. Stop with Ctrl+C.`);
});
