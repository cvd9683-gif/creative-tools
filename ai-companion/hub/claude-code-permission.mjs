#!/usr/bin/env node
/* Claude Code PermissionRequest hook for Derby: lets you Allow or Deny from the Derby Mac app.
   Claude Code runs this when a tool needs your permission and waits for it (it is NOT async).
   It asks the Derby hub, which shows Allow / Deny on that chat's lane, and waits up to about 110 s.
   - Allow / Always allow / Deny in Derby: prints the decision (format from code.claude.com/docs/en/hooks, PermissionRequest).
   - No answer, "Open in Terminal", or the hub isn't running: prints nothing and exits 0, so Claude Code
     goes on with its normal permission prompt in Terminal. */
// Derby's own background run (api/_cli.js) never becomes a lane, asks permission or gets a handoff
if (process.env.DERBY_INTERNAL === "1") process.exit(0);
const PORT = Number(process.env.DERBY_PORT) || 47800;
let input = "";
process.stdin.setEncoding("utf8");
for await (const c of process.stdin) input += c;
let decision = null, updatedPermissions = null;
try {
  const r = await fetch(`http://127.0.0.1:${PORT}/api/claude-code-permission`, {
    method: "POST", headers: { "content-type": "application/json" }, body: input || "{}", signal: AbortSignal.timeout(115_000),
  });
  if (r.ok) ({ decision, updatedPermissions } = await r.json());
} catch (e) { /* hub not running or gave up: Terminal asks as usual */ }
if (decision === "allow" || decision === "deny") {
  const d = decision === "allow" ? { behavior: "allow" } : { behavior: "deny", message: "Denied from Derby" };
  // Always allow: echo back the rules Claude Code itself suggested (code.claude.com/docs/en/hooks, PermissionRequest)
  if (decision === "allow" && Array.isArray(updatedPermissions) && updatedPermissions.length) d.updatedPermissions = updatedPermissions;
  process.stdout.write(JSON.stringify({ hookSpecificOutput: { hookEventName: "PermissionRequest", decision: d } }));
}
process.exit(0);
