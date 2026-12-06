import { test } from "node:test";
import assert from "node:assert/strict";
import { parseTranscript, swapSaving, swapProps, receiptProps, estTokens, handoffMarkdown, toRace, rowsOf, unreadableCount, isJoined } from "../extension/shared/model.js";
import { Session } from "../extension/shared/session.js";

test("paste: splits a labeled conversation into numbered turns", () => {
  const r = parseTranscript("You: Five palettes please.\nChatGPT: 1. Pink\n2. Navy\nYou: Warmer.\nChatGPT: Orange.");
  assert.equal(r.error, null);
  assert.equal(r.service, "chatgpt");
  assert.deepEqual(r.turns, [{ prompt: "Five palettes please.", reply: "1. Pink\n2. Navy" }, { prompt: "Warmer.", reply: "Orange." }]);
});

test("paste: refuses to guess when there are no speaker labels", () => {
  const r = parseTranscript("make me a poster\nhere is a poster");
  assert.ok(r.error);
  assert.equal(r.turns.length, 0);
});

test("paste: needs at least one of the person's messages", () => {
  assert.ok(parseTranscript("Claude: hello").error);
});

test("tokens are estimates at about 4 characters each", () => {
  assert.equal(estTokens(0), 0);
  assert.equal(estTokens(4), 1);
  assert.equal(estTokens(5), 2);
});

test("swap saving: replies skipped by the rewrite, never for a single cited prompt", () => {
  const lane = { turns: [{ prompt: "a".repeat(40), reply: "r".repeat(800) }, { prompt: "b".repeat(40), reply: "s".repeat(800) }, { prompt: "c".repeat(40), reply: "t".repeat(800) }] };
  // cites 1 and 2: prompt1 + reply1 + prompt2 - try = 40 + 800 + 40 - 80 = 800 chars = 200 tokens
  assert.equal(swapSaving(lane, { cite: [1, 2], try: "x".repeat(80) }), 200);
  assert.equal(swapSaving(lane, { cite: [2], try: "x" }), null);
  assert.equal(swapSaving(lane, { cite: [9, 10], try: "x" }), null); // out of range
});

test("swap props quote the person's own prompts, not the model's", () => {
  const lane = { turns: [{ prompt: "first", reply: "r".repeat(900) }, { prompt: "second", reply: "" }] };
  const p = swapProps(lane, { cite: [1, 2], try: "both at once", why: "one ask" });
  assert.deepEqual(p.was, ["first", "second"]);
  assert.equal(p.cite, "#1, #2");
  assert.match(p.saves, /^≈ /);
});

test("receipt: every token figure is an approximation", () => {
  const p = receiptProps({ service: "claude", task: "t", turns: [{ prompt: "p".repeat(400), reply: "r".repeat(4000) }], createdAt: 0, endedAt: 60000 });
  assert.equal(p.promptTokensN, 100);
  assert.equal(p.replyTokensN, 1000);
  for (const k of ["promptTokens", "replyTokens", "total"]) assert.match(p[k], /^≈ /);
  assert.match(p.note, /Claude’s replies/);
});

test("working horse: elapsed comes from when the reply started, never a percentage", () => {
  const now = 100_000;
  const r = toRace({ state: "working", replyStartedAt: now - 30_000, turns: [] }, 0, { now });
  assert.equal(r.elapsed, 30);
  assert.equal(toRace({ state: "idle", turns: [] }, 0, { now }).elapsed, null);
});

test("session: end prints a receipt; undo puts the row back where it was", () => {
  const s = new Session();
  const a = s.addLane({ task: "a" }), b = s.addLane({ task: "b" }), c = s.addLane({ task: "c" });
  s.end(b.id);
  assert.equal(s.state.receipt.laneId, b.id);
  assert.deepEqual(s.state.lanes.map((l) => l.task), ["a", "c"]);
  s.undo();
  assert.deepEqual(s.state.lanes.map((l) => l.task), ["a", "b", "c"]);
  assert.equal(s.state.receipt, null);
});

test("session: a chat that ends on its own prints nothing until End session", () => {
  const s = new Session();
  const a = s.addLane({ task: "a" }), b = s.addLane({ task: "b" });
  s.end(a.id, { tabClosed: true });
  assert.equal(s.state.receipt, null);
  assert.deepEqual(s.state.waiting, []);
  assert.deepEqual(s.state.held, [a.id]);
  s.endSession();
  assert.equal(s.state.receipt.laneId, a.id);
  assert.deepEqual(s.state.queue, [b.id]);
  assert.deepEqual(s.state.held, []);
});

test("session: End session still prints held receipts when no rows are left", () => {
  const s = new Session();
  const a = s.addLane({ task: "a" });
  s.end(a.id, { tabClosed: true });
  s.endSession();
  assert.equal(s.state.receipt.laneId, a.id);
});

test("session: end session prints one receipt per chat, one after another", () => {
  const s = new Session();
  ["a", "b", "c"].forEach((t) => s.addLane({ task: t }));
  s.endSession();
  assert.equal(s.state.lanes.length, 0);
  assert.equal(s.state.queue.length, 2);
  s.receiptDone(); s.receiptDone();
  assert.equal(s.state.queue.length, 0);
  assert.ok(s.state.receipt);
  s.receiptDone();
  assert.equal(s.state.receipt, null);
});

test("session: working → done becomes your turn, unless you're looking at that tab", () => {
  const s = new Session();
  s.updateChat("/chat/1", { title: "x", state: "working" });
  s.updateChat("/chat/1", { state: "done" });
  assert.equal(s.state.lanes[0].state, "your_turn");
  s.updateChat("/chat/2", { title: "y", state: "working" });
  s.updateChat("/chat/2", { state: "done", tabFocused: true });
  assert.equal(s.state.lanes[1].state, "idle");
});

test("session: 'sent this session' only counts messages sent after a chat joined", () => {
  const s = new Session();
  s.updateChat("/chat/1", { title: "x", userMessageCount: 9, state: "idle" });
  assert.equal(s.count, 0);
  s.updateChat("/chat/1", { userMessageCount: 10, state: "working" });
  assert.equal(s.count, 1);
});

test("handoff markdown keeps every field, marking empty ones", () => {
  const md = handoffMarkdown({ goal: "A poster", standing: "", changed: "", failed: "", links: ["https://x.y"], nextStep: "Print" }, { task: "poster", service: "claude" });
  assert.match(md, /## Goal\nA poster/);
  assert.match(md, /## Where things stand\n_\(empty\)_/);
  assert.match(md, /## Files and links\n- https:\/\/x\.y/);
});

test("rows: a chat only gets a row once you send a message in it this session", () => {
  const s = new Session();
  s.updateChat("/chat/open", { title: "Just open", userMessageCount: 4, state: "idle" });
  assert.equal(rowsOf(s.state).length, 0);
  s.updateChat("/chat/open", { userMessageCount: 5, state: "working" });
  assert.deepEqual(rowsOf(s.state).map((l) => l.task), ["Just open"]);
  assert.equal(s.count, 1);
});

test("rows: a chat you never used ends silently, with no receipt", () => {
  const s = new Session();
  s.updateChat("/chat/open", { title: "Just open", userMessageCount: 2, state: "idle" });
  s.end(s.state.lanes[0].id, { tabClosed: true });
  assert.equal(s.state.lanes.length, 0);
  assert.equal(s.state.waiting.length, 0);
  assert.equal(Object.keys(s.state.ended).length, 0);
  s.updateChat("/chat/used", { title: "Used", userMessageCount: 0, state: "idle" });
  s.updateChat("/chat/unused", { title: "Unused", userMessageCount: 0, state: "idle" });
  s.updateChat("/chat/used", { userMessageCount: 1, state: "working" });
  s.endSession();
  assert.equal(s.state.receipt.laneId, Object.values(s.state.ended)[0].id);
  assert.equal(Object.keys(s.state.ended).length, 1);
});

test("rows: chats Derby can't read are one count, never rows", () => {
  const s = new Session();
  s.updateChat("/chat/a", { title: "a", state: "unreadable" });
  s.updateChat("/chat/b", { title: "b", userMessageCount: 0, state: "idle" });
  s.updateChat("/chat/b", { userMessageCount: 1, state: "working" });
  s.updateChat("/chat/b", { state: "unreadable" });
  assert.equal(rowsOf(s.state).length, 0);
  assert.equal(unreadableCount(s.state), 2);
});

test("rows: demo and pasted lanes are on the lawn at once", () => {
  const s = new Session();
  s.addLane({ task: "Pasted", service: "imported" });
  assert.equal(rowsOf(s.state).length, 1);
});

test("rows: chats saved before the row rule count as used only if they hold messages", () => {
  assert.equal(isJoined({ sent: 0, baseSent: 0, turns: [] }), false);
  assert.equal(isJoined({ sent: 3, baseSent: 1 }), true);
  assert.equal(isJoined({ sent: 0, baseSent: 0, turns: [{ prompt: "p", reply: "" }] }), true);
});

test("4 am rollover: rows leave quietly, old receipts don't wait, chats are kept for handoffs", async () => {
  const { emptyState, dayOf } = await import("../extension/shared/session.js");
  const nov25 = new Date(2026, 10, 25, 15).getTime();
  const s = new Session(Object.assign(emptyState(), { startedAt: nov25 }));
  s.addLane({ task: "old chat", sent: 3, joined: true });
  s.addLane({ task: "other", sent: 1, joined: true });
  s.end(s.state.lanes[0].id); // receipt showing
  s.end(s.state.lanes[0].id); // second waits
  assert.ok(s.state.receipt && s.state.waiting.length === 1);
  // same Derby day at 2 am the next night: nothing changes
  assert.equal(s.rollover(new Date(2026, 10, 26, 2).getTime()), false);
  const dec3 = new Date(2026, 11, 3, 13).getTime();
  assert.equal(s.rollover(dec3), true);
  assert.equal(s.state.receipt, null);
  assert.deepEqual([s.state.lanes, s.state.waiting, s.state.held, s.state.queue], [[], [], [], []]);
  assert.equal(s.state.past.length, 1);
  assert.equal(s.state.past[0].day, "2026-11-25");
  assert.equal(s.state.past[0].laneIds.length, 2);
  assert.equal(dayOf(dec3), "2026-12-03");
  // 14 days later the old day is dropped
  s.rollover(new Date(2026, 11, 20, 13).getTime());
  assert.equal(s.state.past.length, 0);
  assert.deepEqual(s.state.ended, {});
});

test("4 am rollover: a chat that's still open keeps its row; a closed one leaves", async () => {
  const { emptyState } = await import("../extension/shared/session.js");
  const s = new Session(Object.assign(emptyState(), { startedAt: new Date(2026, 11, 5, 15).getTime() }));
  const open = s.addLane({ task: "still open", sent: 2, joined: true });
  const shut = s.addLane({ task: "closed", sent: 1, joined: true });
  s.updateLane?.(open.id, { state: "working" });
  s.end(shut.id, { tabClosed: true });
  assert.equal(s.rollover(new Date(2026, 11, 6, 9).getTime()), true);
  assert.deepEqual(s.state.lanes.map((l) => l.id), [open.id]);
  assert.equal(s.state.lanes[0].endedAt, undefined);
  assert.deepEqual(s.state.past[0].laneIds, [shut.id]);
  assert.deepEqual([s.state.held, s.state.waiting, s.state.queue, s.state.receipt], [[], [], [], null]);
  // app chats never say they closed: one that isn't working leaves at 4 am, one that's working stays
  const s2 = new Session(Object.assign(emptyState(), { startedAt: new Date(2026, 11, 5, 15).getTime() }));
  const quiet = s2.addLane({ task: "porty", sent: 1, joined: true, surface: "app" });
  const busy = s2.addLane({ task: "Main Bot", sent: 1, joined: true, surface: "app", state: "working" });
  s2.rollover(new Date(2026, 11, 6, 9).getTime());
  assert.deepEqual(s2.state.lanes.map((l) => l.id), [busy.id]);
  assert.ok(!s2.state.lanes.some((l) => l.id === quiet.id));
  // later that day it closes: it ends as usual, with a receipt waiting for Print
  s.end(open.id, { tabClosed: true });
  assert.ok(s.state.ended[open.id]);
  assert.equal(s.state.lanes.length, 0);
});

test("session: Print shows every ready receipt, closed-on-their-own included, and leaves running chats alone", () => {
  const s = new Session();
  const a = s.addLane({ task: "a" }), b = s.addLane({ task: "b" }), c = s.addLane({ task: "c" }), run = s.addLane({ task: "run" });
  s.end(a.id);                       // receipt a shows
  s.end(b.id);                       // b waits
  s.end(c.id, { tabClosed: true });  // c closed on its own
  s.receiptDone();                   // a done
  assert.equal(s.state.receipt, null);
  s.print();
  assert.equal(s.state.receipt.laneId, c.id);
  assert.deepEqual(s.state.queue, [b.id]);
  assert.deepEqual(s.state.held, []); assert.deepEqual(s.state.waiting, []);
  assert.deepEqual(s.state.lanes.map((l) => l.task), ["run"]);
  s.receiptDone();
  assert.equal(s.state.receipt.laneId, b.id);
});

test("session: only Done makes a receipt go; closed without Done, it waits on the ready list", () => {
  const s = new Session();
  const a = s.addLane({ task: "a" }), b = s.addLane({ task: "b" });
  s.end(a.id); s.end(b.id);
  s.receiptLater();
  assert.equal(s.state.receipt, null);
  assert.deepEqual(s.state.waiting, [a.id, b.id]);
  s.print();
  assert.equal(s.state.receipt.laneId, a.id);
  s.state.held.push(a.id); // listed twice somehow
  s.receiptDone();
  assert.equal(s.state.receipt.laneId, b.id);
  s.receiptDone();
  assert.equal(s.state.receipt, null);
  s.print();
  assert.equal(s.state.receipt, null, "nothing you pressed Done on prints again");
});

test("session: a chat that comes back leaves the ready list; Clear empties it without printing", () => {
  const s = new Session();
  s.updateChat("grok:porty", { service: "grok", title: "porty", userMessageCount: 0 });
  s.updateChat("grok:porty", { userMessageCount: 1, state: "working" });
  const old = s.state.lanes[0];
  s.end(old.id, { tabClosed: true });
  assert.deepEqual(s.state.held, [old.id]);
  s.updateChat("grok:porty", { title: "porty", userMessageCount: 2, state: "working" }); // porty works again
  assert.deepEqual(s.state.held, []);
  assert.ok(s.state.ended[old.id]); // still there for a handoff
  const a = s.addLane({ task: "a" }); s.end(a.id, { tabClosed: true });
  s.clearReady();
  assert.deepEqual(s.state.held, []); assert.equal(s.state.receipt, null);
});

test("session: a cloud session ends without a receipt, whether it closed itself or you pressed End", () => {
  const s = new Session();
  for (const [key, tabClosed] of [["cloud:a", true], ["cloud:b", false]]) {
    const l0 = s.updateChat(key, { service: "claude", title: key, userMessageCount: 0 }); l0.surface = "cloud";
    s.updateChat(key, { userMessageCount: 1, state: "working" });
    s.end(s.state.lanes.find((l) => l.key === key).id, { tabClosed });
  }
  assert.equal(s.state.receipt, null);
  assert.deepEqual(s.state.held, []);
  assert.deepEqual(s.state.waiting, []);
  assert.equal(s.state.lanes.length, 0);
});

test("session: a new chat first seen mid-reply joins at once (its address came with its first message)", async () => {
  const { Session } = await import("../extension/shared/session.js");
  const s = new Session();
  const l = s.updateChat("chatgpt.com/c/new1", { service: "chatgpt", title: "New", userMessageCount: 1, state: "working" });
  assert.equal(l.joined, true);
  const old = s.updateChat("chatgpt.com/c/old1", { service: "chatgpt", title: "Old", userMessageCount: 4, state: "idle" });
  assert.equal(old.joined, false); // an open tab you haven't used yet stays off the lawn
});
