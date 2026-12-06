import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { readUsage, usageOf } from "../hub/transcript.mjs";
import { receiptProps, receiptTips, skillArea, skillDraft, firstPromptDraft } from "../extension/shared/model.js";

const line = (id, u, extra = {}) => JSON.stringify(Object.assign({ type: "assistant", message: { id, role: "assistant", content: [], usage: u } }, extra)) + "\n";

test("usage: Claude Code's own counts, each reply once, only new bytes read", () => {
  const f = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "derby-u-")), "t.jsonl");
  const a = { input_tokens: 10, output_tokens: 50, cache_read_input_tokens: 1000, cache_creation_input_tokens: 200 };
  // one reply saved as two lines (text, then a tool call) with the same id and usage
  fs.writeFileSync(f, JSON.stringify({ type: "user", message: { content: "hi" } }) + "\n" + line("m1", a) + line("m1", a));
  let u = readUsage(f);
  assert.deepEqual(usageOf(u), { input: 10, output: 50, cacheRead: 1000, cacheWrite: 200, calls: 1, lastContext: 1210 });
  // a second reply, half written: the half line waits
  const b = line("m2", { input_tokens: 5, output_tokens: 20, cache_read_input_tokens: 1300, cache_creation_input_tokens: 0 });
  fs.appendFileSync(f, b.slice(0, 30));
  u = readUsage(f, u);
  assert.equal(u.calls, 1);
  fs.appendFileSync(f, b.slice(30) + line("s1", { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 9, cache_creation_input_tokens: 0 }, { isSidechain: true }));
  u = readUsage(f, u);
  assert.deepEqual(usageOf(u), { input: 16, output: 71, cacheRead: 2309, cacheWrite: 200, calls: 3, lastContext: 1305 });
  assert.equal(readUsage(path.join(os.tmpdir(), "nope-derby.jsonl")), null);
});

test("receipt: Claude Code chats are Counted; others are estimates; never a percentage", () => {
  const usage = { input: 4000, output: 1600000, cacheRead: 374000000, cacheWrite: 4800000, calls: 900, lastContext: 180000 };
  const c = receiptProps({ service: "claude", task: "t", turns: [{ prompt: "a", reply: "b" }], usage });
  assert.equal(c.counted, true);
  assert.deepEqual(c.spend.map((r) => r.amt), ["374.0M", "4.8M", "1.6M"]);
  assert.match(c.note, /re-reading/);
  const e = receiptProps({ service: "chatgpt", task: "t", turns: [{ prompt: "p".repeat(400), reply: "r".repeat(4000) }, { prompt: "q", reply: "s" }] });
  assert.equal(e.counted, false);
  for (const r of e.spend) assert.match(r.amt, /^≈ /);
  for (const p of [c, e]) assert.doesNotMatch(JSON.stringify(p), /\d\s?%/);
});

test("next time: tips only for what happened in this chat", () => {
  assert.deepEqual(receiptTips({ turns: [{ prompt: "Write a haiku", reply: "…" }] }), []);
  const turns = [
    { prompt: "Make the permission card show every choice" }, { prompt: "no, this layout is too ugly and too long" },
    { prompt: "make the buttons smaller" }, { prompt: "wait, the menu should look cleaner" },
    { prompt: "actually put Deny next to Allow" }, { prompt: "x".repeat(7000) }, { prompt: "ok the spacing on the card is off" },
  ];
  const kinds = receiptTips({ turns }).map((t) => t.kind);
  assert.deepEqual(kinds, ["skill", "prompt", "paste"]);
  const long = receiptTips({ turns, usage: { input: 1, output: 1, cacheRead: 1, cacheWrite: 1, calls: 60, lastContext: 150000 } });
  assert.equal(long[0].kind, "handoff");
  assert.match(long[0].body, /150k tokens/);
  assert.equal(long.length, 3);
});

test("make a skill: for the area most messages were about, in your own words", () => {
  const turns = [
    { prompt: "Make the permission card show every choice" }, { prompt: "no, this layout is too ugly and too long" },
    { prompt: "make the buttons smaller" }, { prompt: "the menu should look cleaner" }, { prompt: "deploy it" },
  ];
  const a = skillArea(turns);
  assert.equal(a.area.key, "design");
  assert.deepEqual(a.hits.map((p) => p.i), [1, 2, 3, 4]);
  const d = skillDraft(a);
  assert.match(d, /^---\nname: design\ndescription: Use for design work in this project/);
  assert.match(d, /- no, this layout is too ugly and too long/);
  assert.doesNotMatch(d, /deploy it/);
  // one area asked about only once or twice: no skill
  assert.equal(skillArea(turns.slice(0, 2)), null);
  const tip = receiptTips({ turns }).find((t) => t.kind === "skill");
  assert.equal(tip.title, "Make a design skill");
});

test("receipt: a chat Derby saw no text of says so, with no numbers or tips", () => {
  const g = receiptProps({ service: "grok", surface: "app", task: "agendy", turns: [] });
  assert.equal(g.unseen, true);
  assert.deepEqual(g.spend, []);
  assert.deepEqual(g.tips, []);
  assert.match(g.note, /not its text or token counts/);
});

test("say more in the first message: the first message plus what was added later, ready to copy", () => {
  const turns = [{ prompt: "Count the lines in server.mjs" }, { prompt: "no, count only the lines that aren't blank" }, { prompt: "ok" }, { prompt: "wait, also skip comment lines" }];
  assert.equal(firstPromptDraft(turns, [2, 4]), "Count the lines in server.mjs. Count only the lines that aren't blank. Also skip comment lines.");
});
