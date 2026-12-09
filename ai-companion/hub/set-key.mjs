/* Saves your Claude API key on this computer, for Derby's handoffs and prompt swaps.

     pbpaste | npm run set-key        (copy the key first; it never shows on screen or in your shell history)
     npm run set-key -- --remove      (delete it)

   The key goes to ~/.derby/anthropic-key, readable only by your user account. Restart Derby afterwards. */
import fs from "node:fs";
import path from "node:path";
import { KEY_FILE } from "../api/_lib.js";

if (process.argv.includes("--remove")) {
  fs.rmSync(KEY_FILE, { force: true });
  console.log("Removed the saved key.");
  process.exit(0);
}
if (process.stdin.isTTY) {
  console.log("Copy your key, then run:  pbpaste | npm run set-key");
  process.exit(1);
}
let raw = "";
for await (const c of process.stdin) raw += c;
const key = raw.trim();
if (!/^sk-ant-[\w-]{20,}$/.test(key)) {
  console.log("That doesn't look like a Claude API key (they start with sk-ant-). Nothing was saved.");
  process.exit(1);
}
fs.mkdirSync(path.dirname(KEY_FILE), { recursive: true, mode: 0o700 });
fs.writeFileSync(KEY_FILE, key + "\n", { mode: 0o600 });
fs.chmodSync(KEY_FILE, 0o600);
console.log(`Saved to ${KEY_FILE} (only you can read it). Restart Derby to use it.`);
