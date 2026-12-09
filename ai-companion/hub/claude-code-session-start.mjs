#!/usr/bin/env node
/* Claude Code SessionStart hook for Derby: hands Claude the last handoff for this folder's project.
   Only when Cathy has switched "Start Claude Code with the last handoff" on in Derby; otherwise the hub returns
   nothing and this prints nothing. Output format: hookSpecificOutput.additionalContext (code.claude.com/docs/en/hooks).
   Never blocks for long: gives up after 1.5 s, and always exits 0. */
// Derby's own background run (api/_cli.js) never becomes a lane, asks permission or gets a handoff
if (process.env.DERBY_INTERNAL === "1") process.exit(0);
const PORT = Number(process.env.DERBY_PORT) || 47800;
let input = "";
process.stdin.setEncoding("utf8");
for await (const c of process.stdin) input += c;
try {
  const { cwd } = JSON.parse(input || "{}");
  const r = await fetch(`http://127.0.0.1:${PORT}/api/claude-code-context`, {
    method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ cwd }), signal: AbortSignal.timeout(1500),
  });
  const { text } = await r.json();
  if (text) process.stdout.write(JSON.stringify({ hookSpecificOutput: { hookEventName: "SessionStart", additionalContext: text } }));
} catch (e) { /* hub not running, or no handoff: start as usual */ }
process.exit(0);
