/* Shared helpers for Derby's Claude calls. Used two ways:
   - by the local hub on your Mac (hub/server.mjs → /api/handoff, /api/suggest). This is how Derby for Mac runs.
   - as Vercel functions (files starting with "_" are not routes), for the hosted web version.
   The key never leaves the machine that runs this code. Where it comes from, first match wins:
     1. ANTHROPIC_API_KEY in the environment
     2. ~/.derby/anthropic-key (saved by `npm run set-key`, readable only by you)
     3. a Claude Console sign-in from `ant auth login` (the SDK finds it by itself)
   Nothing is stored: the chat goes to Claude, the answer comes back, and that's it. */
import Anthropic from "@anthropic-ai/sdk";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { cliStructured, findClaude } from "./_cli.js";

export const MODEL = "claude-opus-5-5";
const MAX_CHARS = 300_000; // about 75k tokens of chat; longer chats are refused with a plain message, not cut short

export const KEY_FILE = process.env.DERBY_KEY_FILE || path.join(os.homedir(), ".derby", "anthropic-key");
function savedKey() {
  try { return fs.readFileSync(KEY_FILE, "utf8").trim() || null; } catch { return null; }
}
let client = null;
function getClient() {
  if (client) return client;
  const key = process.env.ANTHROPIC_API_KEY ? null : savedKey();
  return (client = key ? new Anthropic({ apiKey: key }) : new Anthropic());
}
/** True when an API key is set or saved. */
export const hasKey = () => !!(process.env.ANTHROPIC_API_KEY || savedKey());
/** Which way Derby can write handoffs here: "api" (a key), "claude-code" (the person's own Claude Code), or null,
    in which case the app asks the chat itself to write it. */
export async function writer() {
  if (hasKey()) return "api";
  return (await findClaude()) ? "claude-code" : null;
}

/** For tests and after `npm run set-key`: forget the client so the next call picks up a new key. */
export function resetClient() { client = null; }

const notConfigured = () => Object.assign(new Error("Derby has no Claude API key yet. See hub/README.md, \"Handoffs and prompt swaps\"."), { status: 503, code: "not_configured" });

/** CORS: the hosted site (same origin) and the Chrome extension may call these functions. */
export function cors(req, res) {
  const origin = req.headers.origin || "";
  const allowedExt = process.env.DERBY_EXTENSION_ID ? "chrome-extension://" + process.env.DERBY_EXTENSION_ID : null;
  if (origin && (origin === allowedExt || (!allowedExt && origin.startsWith("chrome-extension://")))) {
    res.setHeader("Access-Control-Allow-Origin", origin);
    res.setHeader("Vary", "Origin");
    res.setHeader("Access-Control-Allow-Methods", "POST, OPTIONS");
    res.setHeader("Access-Control-Allow-Headers", "content-type");
  }
  if (req.method === "OPTIONS") { res.status(204).end(); return true; }
  if (req.method !== "POST") { res.status(405).json({ error: "method", message: "Use POST." }); return true; }
  if (!process.env.ANTHROPIC_API_KEY) { res.status(503).json({ error: "not_configured", message: "The service isn't switched on yet." }); return true; }
  return false;
}

/** Validates {service, task, transcript:[{prompt, reply}]} and returns the chat, or throws an Error with a status. */
export function parseChat(b) {
  b = b || {};
  const t = Array.isArray(b.transcript) ? b.transcript : null;
  if (!t || !t.length || t.length > 500) throw Object.assign(new Error("Send a chat with at least one message."), { status: 400, code: "bad_request" });
  const turns = t.map((x, i) => ({ n: i + 1, prompt: String(x?.prompt ?? "").slice(0, 100_000), reply: String(x?.reply ?? "").slice(0, 100_000) }));
  const chars = turns.reduce((s, x) => s + x.prompt.length + x.reply.length, 0);
  if (chars > MAX_CHARS) throw Object.assign(new Error("This chat is too long for Derby to read in one go."), { status: 413, code: "too_long" });
  return { service: String(b.service || "AI").slice(0, 20), task: String(b.task || "").slice(0, 120), chatUrl: b.chatUrl ? String(b.chatUrl).slice(0, 500) : null, turns };
}

/** Vercel version of parseChat: sends the error itself and returns null. */
export function readChat(req, res) {
  try { return parseChat(typeof req.body === "string" ? safeJSON(req.body) : req.body); }
  catch (e) { sendError(res, e); return null; }
}
const safeJSON = (s) => { try { return JSON.parse(s); } catch { return {}; } };

const AI_NAME = { claude: "Claude", chatgpt: "ChatGPT", grok: "Grok", gemini: "Gemini" };

/** The chat as plain text with prompt numbers. The person's prompts are numbered #1, #2…; each reply follows its prompt. */
export function transcriptText(chat) {
  const ai = AI_NAME[chat.service] || "AI";
  return chat.turns.map((t) => (t.prompt ? `<prompt n="${t.n}">\n${t.prompt}\n</prompt>\n` : "") + (t.reply ? `<reply to="${t.n}" from="${ai}">\n${t.reply}\n</reply>\n` : "")).join("\n");
}

/** One structured-output call. Returns the parsed object, or throws an Error with a plain message and a status. */
export async function structured({ system, user, schema, maxTokens = 8000 }) {
  if (!hasKey() && process.env.DERBY_NO_CLI !== "1" && (await findClaude())) return cliStructured({ system, user, schema });
  let r;
  try {
    r = await getClient().beta.messages.create({
      model: MODEL,
      max_tokens: maxTokens,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default", // if Opus 5.5 declines, the API retries on its default fallback model in the same call
      output_config: { effort: "medium", format: { type: "json_schema", schema } },
      system,
      messages: [{ role: "user", content: user }],
    });
  } catch (e) {
    // no key or sign-in at all (thrown before any request), or a key Anthropic doesn't accept
    if (!(e instanceof Anthropic.APIError) || e instanceof Anthropic.AuthenticationError || e instanceof Anthropic.PermissionDeniedError) {
      console.error("claude api: not configured", e?.status || "", e?.message);
      throw notConfigured();
    }
    const status = e instanceof Anthropic.RateLimitError ? 429 : e instanceof Anthropic.APIConnectionError ? 503 : e instanceof Anthropic.APIError && e.status >= 500 ? 503 : 502;
    console.error("claude api error", e?.status, e?.message);
    throw Object.assign(new Error(status === 429 || status === 503 ? "The service is busy. Try again in a minute." : "Derby couldn't read this chat."), { status });
  }
  if (r.stop_reason === "refusal") throw Object.assign(new Error("Derby couldn't make this one for this chat."), { status: 422 });
  if (r.stop_reason === "max_tokens") throw Object.assign(new Error("The answer was too long. Try a shorter chat."), { status: 502 });
  const text = r.content.filter((b) => b.type === "text").map((b) => b.text).join("");
  try { return JSON.parse(text); } catch { throw Object.assign(new Error("Derby got an answer it couldn't read."), { status: 502 }); }
}

export function sendError(res, e) {
  res.status(e.status || 500).json({ error: e.code || "failed", message: e.message || "Something went wrong." });
}
