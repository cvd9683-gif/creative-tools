/* Phone settings from Terminal, until the Mac app has a screen for them. Talks to the running hub as the Mac app does
   (with ~/.derby/mac-token). Nothing here sends chat text.

     npm run phone -- status
     npm run phone -- connect https://<your relay>     make this Mac's room on the relay (once)
     npm run phone -- code                             a 6-character code to type on the iPhone (10 minutes)
     npm run phone -- unpair                           unpair every phone
     npm run phone -- ntfy on | off                    buzz the phone on "your turn" through the ntfy app
     npm run phone -- hide-names on | off              the phone sees "Claude chat 1" instead of chat names
     npm run phone -- cloud-key                        a key so cloud Claude Code sessions show on this Mac
     npm run phone -- cloud off                        stop showing cloud sessions */
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const PORT = Number(process.env.DERBY_PORT) || 47800;
const dir = path.dirname(process.env.DERBY_STATE || path.join(os.homedir(), ".derby", "session.json"));
const [cmd, arg] = process.argv.slice(2);
let token;
try { token = fs.readFileSync(path.join(dir, "mac-token"), "utf8").trim(); }
catch { console.error("Start Derby first (the hub writes its token when it starts)."); process.exit(1); }

const hub = async (method, body) => {
  const r = await fetch(`http://127.0.0.1:${PORT}/api/phone`, { method, headers: { "content-type": "application/json", "x-derby-mac": token }, body: body && JSON.stringify(body) })
    .catch(() => { console.error("Derby isn't running."); process.exit(1); });
  const j = await r.json();
  if (!r.ok) { console.error(j.error || "That didn't work."); process.exit(1); }
  return j;
};
const on = arg === "on" ? true : arg === "off" ? false : null;

if (!cmd || cmd === "status") {
  const s = await hub("GET");
  console.log("Relay:      " + (s.relay ? s.relay.url + (s.relay.error ? "  (last try failed: " + s.relay.error + ")" : s.relay.lastSentAt ? "  (sent " + new Date(s.relay.lastSentAt).toLocaleTimeString() + ")" : "") : "not connected"));
  console.log("ntfy:       " + (s.ntfy ? (s.ntfy.on ? "on" : "off") + ", topic " + s.ntfy.topic + " on " + s.ntfy.server : "off"));
  console.log("Hide names: " + (s.hideNames ? "on" : "off"));
  console.log("Cloud:      " + (s.cloud ? "on" + (s.cloud.error ? "  (last try failed: " + s.cloud.error + ")" : "") : "off"));
} else if (cmd === "connect") {
  await hub("POST", { action: "connect", url: arg });
  console.log("Connected. Now run: npm run phone -- code");
} else if (cmd === "code") {
  const j = await hub("POST", { action: "code" });
  console.log("\n   " + j.code.slice(0, 3) + " " + j.code.slice(3) + "\n\nType this in Derby on the iPhone. It works once, for " + Math.round(j.expiresIn / 60) + " minutes.");
} else if (cmd === "unpair") {
  await hub("POST", { action: "unpair" }); console.log("Every phone is unpaired.");
} else if (cmd === "ntfy" && on !== null) {
  const s = await hub("POST", { action: "ntfy", on });
  console.log(on ? "On. In the ntfy app, tap + and subscribe to this topic:\n\n   " + s.ntfy.topic + "\n\nKeep the topic private: anyone who has it can read the buzzes." : "Off.");
} else if (cmd === "hide-names" && on !== null) {
  await hub("POST", { action: "hideNames", on }); console.log(on ? "The phone now sees \"Claude chat 1\" and so on." : "The phone sees chat names again.");
} else if (cmd === "cloud-key") {
  const j = await hub("POST", { action: "cloudKey" });
  const host = new URL(j.relayUrl).host;
  console.log("Cloud sessions are on. Give these to the cloud session's environment (the cloud session can ask for them):\n");
  console.log("   Relay address (not secret):  " + j.relayUrl);
  console.log("   Room (not secret):           " + j.room);
  console.log("   Key (SECRET, for " + host + "):\n\n" + j.cloudKey + "\n");
  console.log("Paste the key only into the secure form the cloud session shows you, never into a chat. Derby keeps no copy.");
} else if (cmd === "cloud" && arg === "off") {
  await hub("POST", { action: "cloudOff" }); console.log("Cloud sessions are off.");
} else {
  console.error("Try: status, connect <url>, code, unpair, ntfy on|off, hide-names on|off, cloud-key, cloud off");
  process.exit(1);
}
