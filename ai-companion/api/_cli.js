/* Handoffs and prompt swaps through the person's own Claude Code, so nobody needs an API key.
   Runs `claude -p` once per request: no tools, no MCP, not saved as a session, in an empty folder, on whatever
   Claude plan the person is signed in with. DERBY_INTERNAL=1 tells Derby's own hooks to stay out of it, so this
   run never shows up as a lane. Only used on a Mac with Claude Code installed; elsewhere `findClaude()` is null. */
import { spawn, execFile } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const TIMEOUT_MS = 150_000;
let found, lookedAt = 0; // found: null = not installed, string = path. A miss is remembered for a minute.

/** The path to the `claude` command, or null. A Mac app's PATH is short, so look in the usual places first. */
export async function findClaude() {
  if (found || (found === null && Date.now() - lookedAt < 60_000)) return found;
  lookedAt = Date.now();
  const home = os.homedir();
  const spots = [process.env.DERBY_CLAUDE, path.join(home, ".local/bin/claude"), path.join(home, ".claude/local/claude"),
    "/opt/homebrew/bin/claude", "/usr/local/bin/claude"].filter(Boolean);
  for (const p of spots) { try { fs.accessSync(p, fs.constants.X_OK); return (found = p); } catch {} }
  if (process.env.DERBY_CLAUDE === "") return (found = null);
  found = await new Promise((resolve) => {
    const shell = process.env.SHELL || "/bin/zsh";
    execFile(shell, ["-lc", "command -v claude"], { timeout: 4000 }, (err, out) => {
      const p = !err && String(out).trim().split("\n").pop();
      resolve(p && p.startsWith("/") ? p : null);
    });
  });
  return found;
}
/** For tests: look again next time. */
export function forgetClaude() { found = undefined; }

const fail = (message, status = 502, code = "failed") => Object.assign(new Error(message), { status, code });

/** One structured answer from Claude Code. Same contract as structured() in _lib.js. */
export async function cliStructured({ system, user, schema }) {
  const bin = await findClaude();
  if (!bin) throw fail("Claude Code isn't installed.", 503, "not_configured");
  const work = fs.mkdtempSync(path.join(os.tmpdir(), "derby-"));
  const env = { ...process.env, DERBY_INTERNAL: "1" };
  delete env.ANTHROPIC_API_KEY; // use the person's Claude plan, not a stray key
  const args = ["-p", "Follow the instructions at the top of the input and answer in the requested format.",
    "--output-format", "json", "--json-schema", JSON.stringify(schema),
    "--tools", "", "--disallowedTools", "mcp__*", "--max-turns", "3", "--no-session-persistence"];
  try {
    const out = await new Promise((resolve, reject) => {
      const child = spawn(bin, args, { cwd: work, env, stdio: ["pipe", "pipe", "pipe"] });
      let so = "", se = "";
      const timer = setTimeout(() => { child.kill("SIGTERM"); reject(fail("It took too long to answer. Try again.", 504)); }, TIMEOUT_MS);
      child.stdout.on("data", (d) => { so += d; });
      child.stderr.on("data", (d) => { se += d; });
      child.on("error", (e) => { clearTimeout(timer); reject(fail("Derby couldn't start Claude Code.", 503, "not_configured")); });
      child.on("close", (code) => { clearTimeout(timer); resolve({ code, so, se }); });
      child.stdin.end(system + "\n\n" + user);
    });
    let j = null;
    try { j = JSON.parse(out.so); } catch {}
    if (!j) {
      console.error("claude code: no JSON", out.code, out.se.slice(0, 300));
      throw fail(/log ?in|auth/i.test(out.so + out.se) ? "Claude Code isn't signed in. Run claude once in Terminal." : "Claude Code didn't answer.", 503);
    }
    if (j.is_error || !j.structured_output) {
      console.error("claude code: error", j.subtype, String(j.result || "").slice(0, 300));
      throw fail(/log ?in|auth/i.test(String(j.result)) ? "Claude Code isn't signed in. Run claude once in Terminal." : "Derby couldn't make this one for this chat.", 502);
    }
    return j.structured_output;
  } finally {
    fs.rm(work, { recursive: true, force: true }, () => {});
  }
}
