/* Derby: shared data helpers. Pure functions, no DOM, no chrome.* — used by the extension, the hosted demo and tests.

   A chat ("lane") keeps its conversation as turns: one user prompt and the reply that followed it.
   Prompts are numbered from 1 in the order the person sent them; that number is the "#3" the UI cites. */

export const CHARS_PER_TOKEN = 4; // PRD F6: "about 4 characters a token". Always shown as ≈ Estimate.

export const estTokens = (chars) => Math.ceil(Math.max(0, chars) / CHARS_PER_TOKEN);

/** "≈ 0.6k" style used on the receipt. Small numbers stay whole so they don't read as 0.0k. */
export function fmtTokens(n, { approx = true } = {}) {
  const v = n >= 1000 ? (n / 1000).toFixed(1) + "k" : String(Math.max(0, Math.round(n / 10) * 10 || (n > 0 ? n : 0)));
  return (approx ? "≈ " : "") + v;
}

export const clock = (d) => new Date(d).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
export const day = (d) => new Date(d).toLocaleDateString([], { weekday: "short", month: "short", day: "numeric" });

export const SERVICE_NAME = { claude: "Claude", chatgpt: "ChatGPT", gemini: "Gemini", grok: "Grok", codex: "Codex", imported: "Imported" };

/** Character totals for a lane's turns. */
export function charTotals(turns = []) {
  let promptChars = 0, replyChars = 0, replies = 0;
  for (const t of turns) {
    promptChars += (t.prompt || "").length;
    if (t.reply) { replyChars += t.reply.length; replies += 1; }
  }
  return { promptChars, replyChars, prompts: turns.length, replies };
}

/** Everything the Receipt component needs, from a lane. Every number here is an estimate from text length. */
export function receiptProps(lane, { now = Date.now() } = {}) {
  const turns = lane.turns || [];
  const { promptChars, replyChars, prompts, replies } = charTotals(turns);
  // If Derby only counted messages (e.g. a live chat whose text it couldn't read), fall back to stored char counts.
  const pc = promptChars || lane.promptChars || 0, rc = replyChars || lane.replyChars || 0;
  const pt = estTokens(pc), rt = estTokens(rc);
  const svc = SERVICE_NAME[lane.service] || lane.service;
  const started = lane.createdAt || now, ended = lane.endedAt || now;
  return {
    service: lane.service, task: lane.task,
    date: day(started) + " · " + clock(started) + "–" + clock(ended),
    prompts: prompts || lane.sent || 0, replies: replies || 0,
    promptTokens: fmtTokens(pt), replyTokens: fmtTokens(rt), total: fmtTokens(pt + rt),
    promptTokensN: pt, replyTokensN: rt,
    note: pt + rt === 0 ? "Derby didn't see any text in this chat." : rt >= pt ? "Most of this chat is " + svc + "’s replies. Asking for shorter answers saves the most." : "Most of this chat is your prompts. Shorter prompts save the most.",
  };
}

/** Working horse: seconds since the reply started. Null when not working. */
export const elapsedSec = (lane, now = Date.now()) => (lane.state === "working" && lane.replyStartedAt ? Math.max(0, (now - lane.replyStartedAt) / 1000) : null);

/** Lane → props for Derby.Lawn / RaceCard. */
export function toRace(lane, i, { now = Date.now(), drift = 1.6 } = {}) {
  const turns = lane.turns || [];
  const last = turns.length ? turns[turns.length - 1] : null;
  const steps = lane.state === "idle" || lane.state === "unreadable" ? [] : (lane.steps || []).map((s) => ({ t: s.label, done: lane.state === "your_turn" ? true : !!s.done }));
  return {
    n: i + 1, service: lane.service, task: lane.task, state: lane.state, sent: lane.sent || turns.length,
    prompt: lane.lastPrompt || (last && last.prompt) || "", cite: "#" + (lane.lastPromptIndex || turns.length || lane.sent || 1),
    cloud: lane.surface === "cloud",
    steps, enter: lane.enter, leave: lane.leave, arrive: lane.arrive,
    lastTime: lane.project && lane.project.last ? { project: lane.project.name, nextStep: lane.project.last.fields?.nextStep || "" } : null,
    elapsed: lane.state === "working" ? elapsedSec(lane, now) : lane.arrive ? lane.arriveFrom ?? 60 : null,
    drift,
  };
}

/* ---------- Paste-in (F10) ---------- */

const SPEAKER = /^\s*(?:\*\*)?(you|me|user|human|prompt|claude|chatgpt|gpt|gemini|grok|assistant|ai|answer|reply)(?:\*\*)?\s*[:：]\s?/i;
const isUser = (w) => /^(you|me|user|human|prompt)$/i.test(w);

/** Splits a pasted conversation into turns. Each message must start with a speaker, e.g. "You:" / "Claude:".
    Returns {turns, service, error}. Doesn't guess who said what when the paste has no speaker labels. */
export function parseTranscript(text) {
  const lines = String(text || "").replace(/\r\n?/g, "\n").split("\n");
  const msgs = [];
  let service = null;
  for (const line of lines) {
    const m = line.match(SPEAKER);
    if (m) {
      const who = m[1];
      if (!isUser(who) && !service) service = /claude/i.test(who) ? "claude" : /chatgpt|gpt/i.test(who) ? "chatgpt" : /gemini/i.test(who) ? "gemini" : /grok/i.test(who) ? "grok" : null;
      msgs.push({ user: isUser(who), text: line.slice(m[0].length) });
    } else if (msgs.length) {
      msgs[msgs.length - 1].text += "\n" + line;
    } else if (line.trim()) {
      return { turns: [], service: null, error: "Derby couldn't tell who said what. Start each message with “You:” or the AI's name, like “Claude:”." };
    }
  }
  const turns = [];
  for (const m of msgs) {
    const t = m.text.trim();
    if (!t) continue;
    if (m.user) turns.push({ prompt: t, reply: "" });
    else if (turns.length) turns[turns.length - 1].reply = (turns[turns.length - 1].reply ? turns[turns.length - 1].reply + "\n\n" : "") + t;
    else turns.push({ prompt: "", reply: t }); // a reply before any prompt: keep the text, no prompt number
  }
  const real = turns.filter((t) => t.prompt);
  if (!real.length) return { turns: [], service, error: "Derby didn't find any of your messages. Start each of yours with “You:”." };
  return { turns: turns.filter((t) => t.prompt || t.reply), service, error: null };
}

/** The transcript as numbered lines, for the consent preview and for the API. Prompts are numbered; replies follow them. */
export function transcriptLines(lane) {
  const svc = SERVICE_NAME[lane.service] || "AI";
  const out = [];
  (lane.turns || []).forEach((t, i) => {
    if (t.prompt) out.push(["You #" + (i + 1) + " ", t.prompt]);
    if (t.reply) out.push([svc + " ", t.reply]);
  });
  return out;
}

export function transcriptForApi(lane) {
  return (lane.turns || []).map((t, i) => ({ n: i + 1, prompt: t.prompt || "", reply: t.reply || "" }));
}

/* ---------- Prompt swap saving (F8): computed here, never by the model ---------- */

/** Replies the rewrite would likely have skipped: every cited round except the last one, plus the cited prompts
    themselves, minus the new prompt. Null when there's no sensible estimate (one cited prompt, or no saving). */
export function swapSaving(lane, swap) {
  const turns = lane.turns || [];
  const cites = [...new Set((swap.cite || []).filter((n) => n >= 1 && n <= turns.length))].sort((a, b) => a - b);
  if (cites.length < 2) return null;
  let chars = 0;
  cites.forEach((n, k) => {
    const t = turns[n - 1];
    chars += (t.prompt || "").length;
    if (k < cites.length - 1) chars += (t.reply || "").length;
  });
  chars -= (swap.try || "").length;
  const tok = estTokens(chars);
  return tok >= 50 ? tok : null;
}

/** API swap → PromptSwap props. Quotes come from Derby's own copy of the chat, not the model, so they're the person's real words. */
export function swapProps(lane, swap) {
  const turns = lane.turns || [];
  const cites = (swap.cite || []).filter((n) => n >= 1 && n <= turns.length);
  const saved = swap.savedTokensEst ?? swapSaving(lane, swap);
  return {
    cite: cites.map((n) => "#" + n).join(", "),
    was: cites.map((n) => turns[n - 1].prompt),
    try: swap.try, why: swap.why,
    saves: saved ? fmtTokens(saved) + " fewer tokens" : "No estimate for this one",
  };
}

/* ---------- Handoff (F7) ---------- */

export const HANDOFF_FIELDS = [
  // Cathy's six-point handoff (cathy-brain handoffs/_template.md), worded for a chat
  ["goal", "Goal"], ["standing", "Where things stand"], ["links", "Files and links"], ["changed", "What changed"], ["failed", "What didn't work (don't repeat)"], ["nextStep", "Next step"],
];

export function handoffMarkdown(h, lane) {
  const svc = SERVICE_NAME[lane?.service] || "";
  const lines = ["# Handoff: " + (lane?.task || "chat"), ""];
  if (svc) lines.push("_From a " + svc + " chat" + (lane?.chatUrl ? " (" + lane.chatUrl + ")" : "") + ", made with Derby._", "");
  for (const [k, label] of HANDOFF_FIELDS) {
    const v = Array.isArray(h[k]) ? h[k].filter(Boolean).map((x) => "- " + x).join("\n") : (h[k] || "").trim();
    lines.push("## " + label, v || "_(empty)_", "");
  }
  return lines.join("\n").trim() + "\n";
}

/* The handoff file (Cathy, Dec 4: "the whole point is context"). Make a handoff saves this as a .md file right away,
   so the next AI can pick the work up. It's copied from the chat, not summarized: the goal is the first prompt, the
   rest is the prompts, the replies, what the AI did (when Derby saw it) and the checklist. Nothing is made up; a part
   Derby didn't see says so. turns: [{prompt, reply, did?: ["Edited a.js", …]}]. files: {changed: [], read: []}. */
export function handoffDoc(lane, { turns = lane?.turns || [], files = null, now = Date.now() } = {}) {
  const svc = SERVICE_NAME[lane?.service] || "AI";
  const ai = lane?.service === "codex" ? "Codex" : svc;
  const where = lane?.surface === "terminal" ? (lane.service === "codex" ? "a Codex session" : "a Claude Code chat") : lane?.surface === "app" ? "the " + svc + " app" : lane?.surface === "cloud" ? "a cloud Claude Code session" : "a " + svc + " chat";
  const when = new Date(now).toLocaleString("en-US", { weekday: "short", month: "short", day: "numeric", year: "numeric", hour: "numeric", minute: "2-digit" });
  const block = (t) => String(t || "").trim();
  const quote = (t) => block(t).split("\n").map((x) => "> " + x).join("\n");
  const todos = Array.isArray(lane?.todos) ? lane.todos : [];
  const open = todos.filter((t) => t.status !== "completed");
  const said = turns.filter((t) => block(t.prompt) || block(t.reply));
  const lastReply = [...said].reverse().find((t) => block(t.reply));
  const changed = files?.changed || [], read = files?.read || [];
  const L = ["# Handoff: " + (lane?.task || "chat"), ""];
  L.push("From " + where + (lane?.cwd ? " in `" + lane.cwd + "`" : "") + (lane?.chatUrl ? " (" + lane.chatUrl + ")" : "") + ", " + when + ". Made by Derby. The prompts and replies below are copied from the chat, not summarized.", "");
  L.push("## For the next AI", "This is the record of an earlier chat. Read it all before you start. Pick up from \"Where it stopped\". Don't redo what's already done unless asked.", "");
  L.push("## Goal", said.length && block(said[0].prompt) ? quote(said[0].prompt) + "\n\n_The first message in the chat._" : "_Derby didn't see a message in this chat._", "");
  L.push("## Where it stopped");
  L.push("- " + (lane?.state === "working" ? ai + " was still working." : lane?.endedAt ? "The chat was ended." : ai + " had finished and was waiting for the next message."));
  if (open.length) L.push("- Still open on the checklist: " + open.map((t) => t.content).join("; ") + ".");
  if (lastReply) L.push("", "Last reply from " + ai + ":", "", quote(lastReply.reply));
  else L.push("- Derby didn't see " + ai + "'s replies in this chat.");
  L.push("");
  if (todos.length) L.push("## Checklist", ...todos.map((t) => "- [" + (t.status === "completed" ? "x" : " ") + "] " + t.content), "");
  if (changed.length) L.push("## Files changed", ...changed.map((f) => "- `" + f + "`"), "");
  if (read.length) L.push("## Files read", ...read.map((f) => "- `" + f + "`"), "");
  L.push("## The conversation", "");
  if (!said.length) L.push("_Derby didn't see any messages in this chat._", "");
  said.forEach((t, i) => {
    if (block(t.prompt)) L.push("### You #" + (i + 1), "", block(t.prompt), "");
    if (Array.isArray(t.did) && t.did.length) L.push("_What " + ai + " did:_", ...t.did.map((d) => "- " + d), "");
    if (block(t.reply)) L.push("### " + ai + " #" + (i + 1), "", block(t.reply), "");
  });
  return L.join("\n").replace(/\n{3,}/g, "\n\n").trim() + "\n";
}

/** A file name for the handoff: "pull-the-latest-handoff-2026-12-04.md". */
export function handoffFileName(lane, now = Date.now()) {
  const slug = String(lane?.task || "chat").toLowerCase().normalize("NFKD").replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 40).replace(/-+$/, "") || "chat";
  const d = new Date(now), pad = (n) => String(n).padStart(2, "0");
  return slug + "-handoff-" + d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) + ".md";
}

/** The six-point fields for a project's "last handoff", taken from the same record (no guessing). */
export function handoffFieldsFrom(lane, { turns = lane?.turns || [], files = null } = {}) {
  const said = turns.filter((t) => String(t.prompt || "").trim());
  const open = (Array.isArray(lane?.todos) ? lane.todos : []).filter((t) => t.status !== "completed");
  const last = [...turns].reverse().find((t) => String(t.reply || "").trim());
  return { goal: said.length ? said[0].prompt.trim() : "", standing: last ? last.reply.trim().slice(0, 1500) : "", links: (files?.changed || []).slice(0, 30), changed: "", failed: "", nextStep: open.length ? open[0].content : "" };
}

export const uid = () => Math.random().toString(36).slice(2, 10) + Date.now().toString(36).slice(-4);

/* Which chats get a row (Cathy, Nov 30): only chats you've sent a message in this session, and only ones Derby can
   read. Lanes saved before this rule have no `joined` field: they count as joined only if they hold any messages. */
export const isJoined = (lane) => lane.joined ?? ((lane.sent || 0) > (lane.baseSent || 0) || (lane.turns || []).length > 0);
/** The rows on the lawn, in the order they joined the session's lane list. */
export const rowsOf = (s) => s.lanes.filter((l) => isJoined(l) && l.state !== "unreadable");
/** Open chats Derby can't read right now, used or not: one quiet note, never a row each, never "running". */
export const unreadableCount = (s) => s.lanes.filter((l) => l.state === "unreadable").length;

/* When Derby has no way to call Claude (no Claude Code, no key), the chat itself writes the handoff or the shorter
   prompts: Derby copies one of these requests and the person pastes it into that chat. Nothing leaves the Mac. */
export function handoffRequest() {
  return [
    "Write a handoff note for this conversation, so I can pick it up later in a new chat or another tool.",
    "Use only what's in this conversation. If it doesn't say, leave that part empty. Don't invent names, dates or links.",
    "Use these six headings, in plain short sentences:",
    "",
    "Goal: what I'm trying to make or decide, in one sentence.",
    "Where things stand: what's settled and what's still open.",
    "Files and links: files, URLs and documents named here, exactly as written.",
    "What changed: choices made or things revised in this chat.",
    "What didn't work (don't repeat): what failed and why.",
    "Next step: the single most concrete next action.",
  ].join("\n");
}

export function swapRequest() {
  return [
    "Look back at the prompts I wrote in this conversation.",
    "Pick up to two that could have been shorter or clearer and still got the same result.",
    "For each one: quote my prompt, then a shorter version I could try next time, then one sentence on why it works.",
    "Don't comment on how many messages I sent or whether I should use AI less.",
  ].join("\n");
}
