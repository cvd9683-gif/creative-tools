/* Derby session: the state behind the widget, and every action that changes it.
   Pure JS (no DOM, no chrome.*). The extension's service worker owns one and saves it to chrome.storage.local;
   the hosted demo owns one in memory. Animation (rows rising, the run-in) is the widget's job, not this file's. */

import { uid, isJoined } from "./model.js";

export const emptyState = () => ({
  id: uid(), startedAt: Date.now(),
  lanes: [],        // live rows, in the order chats were opened (never reordered)
  ended: {},        // id -> lane, kept so receipts and handoffs still work after a row is gone
  receipt: null,    // {laneId, state: "consent"|"loading"|"done"|"error", swaps?, error?}
  waiting: [],      // lane ids whose receipt waits in the slot (you pressed End while another receipt was showing)
  held: [],         // lane ids that ended on their own (tab closed, Claude Code quit): receipts print at End session
  queue: [],        // lane ids still to print after "End session"
  lastEnded: null,  // {laneId, at, tabClosed} for Undo
  past: [],         // [{day, laneIds}] earlier days, put away at 4 am; kept 14 days for handoffs and projects
  muted: false,
  badge: true,
});

/** Derby's day runs 4 am to 4 am, local time: a late-night chat still belongs to "today". */
export const dayOf = (t) => { const d = new Date(t - 4 * 3600e3); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; };

export class Session {
  constructor(state, { onChange } = {}) {
    this.s = state || emptyState();
    this.onChange = onChange || (() => {});
  }
  get state() { return this.s; }
  emit() { this.onChange(this.s); }

  lane(id) { return this.s.lanes.find((l) => l.id === id) || this.s.ended[id] || null; }

  /** Messages sent since each chat joined the session. */
  get count() {
    const all = [...this.s.lanes, ...Object.values(this.s.ended)];
    return all.reduce((n, l) => n + Math.max(0, (l.sent || 0) - (l.baseSent || 0)), 0);
  }

  /** A lane added directly (demo, paste-in) is on the lawn at once. Chats seen by a reader join later (updateChat). */
  addLane(l) {
    const lane = Object.assign({ id: uid(), service: "claude", task: "New chat", state: "idle", sent: 0, baseSent: 0, turns: [], steps: [], createdAt: Date.now(), joined: true }, l);
    this.s.lanes.push(lane);
    this.emit();
    return lane;
  }

  /** From a site reader (content/core.js) or the hub. Finds the lane by chat key (host + path) or creates one.
      A chat only gets a row once you send a message in it during the session (`joined`). Until then it's watched
      quietly: open tabs you aren't using stay off the lawn, and ending them prints nothing. */
  updateChat(key, u) {
    // A new chat starts at a temporary address (chatgpt.com/, then /c/local-chatgpt:…) and gets its real one a few
    // seconds later. The tab says where it came from (prevKey), so the same lane moves to the new address instead of
    // a second lane appearing (Cathy, Dec 7: one chat showed twice, plus a lane called just "ChatGPT").
    if (u.prevKey && u.prevKey !== key) {
      const old = this.s.lanes.find((l) => l.key === u.prevKey);
      if (old) { if (!this.s.lanes.some((l) => l.key === key)) old.key = key; else this.end(old.id, { tabClosed: true }); }
    }
    let lane = this.s.lanes.find((l) => l.key === key);
    if (!lane) {
      if (u.state === "closed") return null;
      // A new chat gets its address only after its first message (chatgpt.com/ → /c/…, the Claude app's new chat), so
      // Derby first sees it mid-reply with that message already there. Seen working, the message that started the
      // reply was sent now: it counts (Cathy, Dec 6: a new ChatGPT chat and a new Claude app chat never got a row).
      const n = u.userMessageCount || 0, base = u.state === "working" ? Math.max(0, n - 1) : n;
      lane = this.addLane({ key, service: u.service || "claude", task: u.title || "New chat", sent: n, baseSent: base, chatUrl: u.chatUrl, tabId: u.tabId, state: "idle", joined: false });
      // The chat came back (Cathy, Dec 4: porty showed as "receipt ready" while it was running again). Its old receipt
      // leaves the ready list; the chat itself stays in `ended` so a handoff can still be made from it.
      const back = (id) => (this.s.ended[id] || {}).key === key;
      this.s.held = (this.s.held || []).filter((id) => !back(id));
      this.s.waiting = this.s.waiting.filter((id) => !back(id));
      this.s.queue = this.s.queue.filter((id) => !back(id));
    }
    const was = lane.state;
    if (u.title && !lane.renamed) lane.task = u.title;
    if (u.chatUrl) lane.chatUrl = u.chatUrl;
    if (u.tabId != null) lane.tabId = u.tabId;
    if (u.userMessageCount != null) lane.sent = Math.max(lane.sent, u.userMessageCount);
    if (!lane.joined && lane.sent > lane.baseSent) { lane.joined = true; lane.joinedAt = Date.now(); }
    if (u.lastPrompt != null) { lane.lastPrompt = u.lastPrompt; lane.lastPromptIndex = u.lastPromptIndex; }
    if (u.steps) lane.steps = u.steps.map((t, i, a) => ({ label: t, done: i < a.length - 1 }));
    if (u.turns) lane.turns = u.turns;
    if (u.promptChars != null) { lane.promptChars = u.promptChars; lane.replyChars = u.replyChars; }
    if (u.state) {
      if (u.state === "working" && was !== "working") { lane.replyStartedAt = Date.now(); lane.steps = u.steps ? lane.steps : []; }
      if (u.state === "done") lane.state = was === "working" ? (u.tabFocused ? "idle" : "your_turn") : was === "your_turn" ? "your_turn" : "idle";
      else lane.state = u.state; // working | idle | unreadable
      if (lane.state !== "working") lane.replyStartedAt = lane.state === "your_turn" ? lane.replyStartedAt : null;
    }
    this.emit();
    return lane;
  }

  /** Open: the person is looking at it now, so "Your turn" clears (PRD F5). */
  seen(id) {
    const l = this.lane(id); if (!l) return;
    if (l.state === "your_turn") { l.state = "idle"; l.replyStartedAt = null; }
    l.lastSeenAt = Date.now();
    this.emit();
  }

  rename(id, task) { const l = this.lane(id); if (l && task.trim()) { l.task = task.trim(); l.renamed = true; this.emit(); } }

  /** End one chat: the row goes, and its receipt prints (or waits in the slot). */
  end(id, { tabClosed = false } = {}) {
    const i = this.s.lanes.findIndex((l) => l.id === id); if (i < 0) return;
    const [lane] = this.s.lanes.splice(i, 1);
    if (!isJoined(lane)) { this.emit(); return; } // never on the lawn: nothing to sink, no receipt
    lane.endedAt = Date.now();
    if (lane.state === "working") lane.state = "idle";
    this.s.ended[lane.id] = lane;
    this.s.lastEnded = { laneId: lane.id, at: i, tabClosed };
    // A cloud session sends Derby no text, so its receipt would be empty: it ends quietly (Dec 6)
    if (lane.surface === "cloud") { this.emit(); return; }
    // Ended on its own: no slip, no print. Its receipt comes with the others at End session (Cathy, Dec 2).
    if (tabClosed) (this.s.held ||= []).push(lane.id);
    else if (this.s.receipt) this.s.waiting.push(lane.id);
    else this.s.receipt = { laneId: lane.id, state: "consent" };
    this.emit();
  }

  undo() {
    const le = this.s.lastEnded; if (!le) return null;
    const lane = this.s.ended[le.laneId]; if (!lane) return null;
    delete this.s.ended[le.laneId];
    delete lane.endedAt;
    if (this.s.receipt && this.s.receipt.laneId === lane.id) this.s.receipt = null;
    this.s.waiting = this.s.waiting.filter((x) => x !== lane.id);
    this.s.held = (this.s.held || []).filter((x) => x !== lane.id);
    this.s.lanes.splice(Math.min(le.at, this.s.lanes.length), 0, lane);
    this.s.lastEnded = null;
    this.emit();
    return lane;
  }

  /** "Print" on the one "receipts ready" note (Cathy, Dec 4): every waiting receipt prints, one after another, both
      chats you ended while a receipt showed and chats that closed on their own. Running chats are left alone. */
  print() {
    const showing = this.s.receipt && this.s.receipt.laneId;
    const ready = [...new Set([...this.s.queue, ...(this.s.held || []), ...this.s.waiting])].filter((id) => id !== showing && this.s.ended[id]);
    this.s.held = []; this.s.waiting = [];
    this.s.queue = ready;
    if (!this.s.receipt) this.s.receipt = this.s.queue.length ? { laneId: this.s.queue.shift(), state: "consent" } : null;
    this.emit();
  }

  /** "Clear" on the receipts-ready note: the ready receipts go without printing (old ones you don't need). The chats
      stay in `ended`, and leave into their project at 4 am like everything else. */
  clearReady() {
    this.s.held = []; this.s.waiting = [];
    if (!this.s.receipt) this.s.queue = [];
    this.emit();
  }

  /** The receipt was closed without Done (Back, clicked away, Derby quit): it and the ones not shown yet go back to
      the ready list, so none is left open where nobody can see it. Only Done makes a receipt go (Cathy, Dec 4). */
  receiptLater() {
    if (!this.s.receipt) return;
    const rest = this.s.queue.splice(0);
    this.s.waiting = [...new Set([this.s.receipt.laneId, ...rest, ...this.s.waiting])];
    this.s.receipt = null;
    this.emit();
  }

  setReceipt(patch) { if (this.s.receipt) { Object.assign(this.s.receipt, patch); this.emit(); } }

  rate(id, v) { const l = this.lane(id); if (l) { l.rating = l.rating === v ? null : v; this.emit(); } }

  /** Done / Next receipt. */
  receiptDone() {
    // Done: this receipt is gone for good, wherever else it was listed, so Print never shows it again (Cathy, Dec 4)
    const gone = this.s.receipt && this.s.receipt.laneId;
    if (gone) { const keep = (id) => id !== gone; this.s.queue = this.s.queue.filter(keep); this.s.waiting = this.s.waiting.filter(keep); this.s.held = (this.s.held || []).filter(keep); }
    this.s.receipt = null;
    this.s.lastEnded = null;
    const next = this.s.queue.shift() || null;
    if (next) this.s.receipt = { laneId: next, state: "consent" };
    this.emit();
  }

  /** End session: every row ends; receipts print one after another, starting with chats that ended on their own. */
  endSession() {
    this.s.lanes = this.s.lanes.filter(isJoined); // chats you never used just go
    const ids = [...(this.s.held || []), ...this.s.lanes.map((l) => l.id)];
    this.s.held = [];
    if (!ids.length) { this.emit(); return; }
    const now = Date.now();
    this.s.lanes.forEach((l) => { l.endedAt = now; if (l.state === "working") l.state = "idle"; this.s.ended[l.id] = l; });
    this.s.lanes = [];
    const first = this.s.receipt ? null : ids.shift();
    this.s.queue.push(...ids);
    if (first) this.s.receipt = { laneId: first, state: "consent" };
    this.s.lastEnded = null;
    this.emit();
  }

  /** At 4 am the day is put away (Cathy, Dec 3): every row leaves quietly, nothing prints, and no old receipt is left
      waiting. The chats stay in `past` for 14 days so their handoffs can be made later. Returns true if it rolled over. */
  rollover(now = Date.now()) {
    const day = dayOf(this.s.startedAt || now);
    if (day === dayOf(now)) return false;
    // Chats still open keep their row into the new day: you're still working in them (Dec 6). Only closed ones leave.
    // App chats (the Claude app, Grok bots) never tell Derby they closed, so they stay only while working; they get a
    // row again the next time they work.
    const open = this.s.lanes.filter((l) => l.surface !== "app" || l.state === "working");
    const ids = new Set([...(this.s.held || []), ...this.s.waiting, ...this.s.queue, ...(this.s.receipt ? [this.s.receipt.laneId] : [])].filter((id) => this.s.ended[id]));
    const past = [...(this.s.past || []), ...(ids.size ? [{ day, laneIds: [...ids] }] : [])];
    const cutoff = dayOf(now - 14 * 86400e3);
    const keep = past.filter((p) => p.day >= cutoff);
    const kept = new Set(keep.flatMap((p) => p.laneIds));
    const ended = Object.fromEntries(Object.entries(this.s.ended).filter(([id]) => kept.has(id)));
    const { muted, badge } = this.s;
    this.s = Object.assign(emptyState(), { muted, badge, ended, past: keep, startedAt: now, lanes: open });
    this.emit();
    return true;
  }

  toggleMute() { this.s.muted = !this.s.muted; this.emit(); }
  setBadge(on) { this.s.badge = !!on; this.emit(); }

  /** Clear all data (Settings). Keeps the person's preferences. */
  clear() { const { muted, badge } = this.s; this.s = Object.assign(emptyState(), { muted, badge }); this.emit(); }
}
