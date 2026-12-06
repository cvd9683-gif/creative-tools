/* The hub's own page: every chat on one lawn, wherever it runs. Served by hub/server.mjs. */
import Derby from "/extension/shared/derby.mjs";
import { createWidget } from "/extension/shared/widget.js";
import { createDemo } from "/extension/shared/demo.js";
import { rowsOf } from "/extension/shared/model.js";
import { hubStore, surfaceOf } from "/extension/shared/hub.js";
import { requestHandoff, requestSwaps } from "/extension/shared/api.js";
import { unlockBell } from "/extension/shared/bell.js";

const $ = (s) => document.querySelector(s);
let mode = "live", demo = null, widget = null;
const live = hubStore({ base: location.origin, onChange: () => { if (mode === "live" && widget) { widget.render(); foot(); ready(); } } });
/* In the Mac app the page stays hidden (and reports no height) until the hub's state has drawn once, so the window
   never flashes the empty lawn's "Chats from Chrome…" before the real rows or receipt (Cathy, Dec 4: "why is it
   blinking"). The handoff page waits for the handoff itself (below). */
const waitFor = new URLSearchParams(location.search);
let shown = !waitFor.has("mac");
function ready(force) {
  if (shown || (waitFor.has("handoff") && !force)) return;
  shown = true; document.documentElement.classList.remove("mac-wait"); report && report();
}
let report = null;
if (!shown) {
  document.documentElement.classList.add("mac-wait");
  const st = document.createElement("style"); st.textContent = ".mac-wait body { visibility: hidden; }"; document.head.appendChild(st);
  setTimeout(() => ready(true), 4000); // never stay hidden for good if something goes wrong
}
const demoStore = {
  state: () => demo.session.state, count: () => demo.session.count, lane: (id) => demo.session.lane(id),
  do: async (action, ...args) => demo.session[action](...args),
};
const cur = () => (mode === "demo" ? demoStore : live);
const store = { state: () => cur().state(), count: () => cur().count(), lane: (id) => cur().lane(id), do: (...a) => cur().do(...a) };

const WHERE = { terminal: "This chat is in your Terminal (Claude Code)", app: "This chat is in the desktop app", pasted: "This chat was pasted in" };
const host = {
  get demo() { return mode === "demo"; },
  hosted: false,
  openChat: (lane) => {
    if (mode === "demo") return widget.toast("This is a made-up chat, so there's nothing to open");
    const where = surfaceOf(lane);
    if (where === "browser" && lane.chatUrl) { window.open(lane.chatUrl, "_blank", "noopener"); store.do("seen", lane.id); }
    else { widget.toast(WHERE[where] || "Derby can't open this chat from here"); store.do("seen", lane.id); }
  },
  openSettings: () => widget.toast("Settings live in the Chrome extension for now"),
  openPaste: () => widget.toast("Paste-in lives in the Chrome extension for now"),
  tryDemo: () => { mode = "demo"; demo = createDemo({ onChange: () => widget.render() }); demo.reset(); demo.start(); widget.render(); foot(); },
  exitDemo: () => { if (demo) demo.stop(); demo = null; mode = "live"; widget.render(); foot(); },
  getTranscript: async (lane) => lane,
  swaps: (lane, t) => (lane.demo ? demo.swaps(lane) : requestSwaps(lane, t)),
  handoff: (lane, t) => (lane.demo ? demo.handoff(lane) : requestHandoff(lane, t)),
  // which way the hub can write handoffs: "api", "claude-code", or null (then Derby asks the chat itself)
  writer: async () => (await (await fetch("/api/writer")).json()).writer,
  get projects() { return mode === "demo" ? null : () => live.projects(); },
  saveHandoff: (lane, o) => live.project(Object.assign({ action: "saveHandoff", laneId: lane.id }, o)),
  // Make a handoff: the hub makes the .md file; Download (save) writes it to Downloads (Claude Code chats include their full transcript)
  handoffFile: async (lane, save) => (await fetch("/api/handoff-file", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ laneId: lane.id, save: !!save }) })).json(),
  reveal: (file) => fetch("/api/reveal", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ path: file }) }),
  // In the Mac app a new receipt opens at its top (Cathy, Dec 6: it opened in the middle). The page is reused between
  // receipts, so it kept the last one's scroll; the print animation and late fonts can move it again, so it's set twice more.
  onRender: (s) => {
    foot();
    const id = mac && s && s.receipt ? s.receipt.laneId : null;
    if (id && id !== topFor) { const up = () => window.scrollTo(0, 0); up(); requestAnimationFrame(up); setTimeout(up, 300); setTimeout(up, 1000); }
    topFor = id;
  },
};
/* Mac mode (?mac=1): the page inside Derby for Mac's window. Everything stays (receipts, status line, End session);
   the Mac app rings the bell itself, and the page reports its height so the window can fit it. */
const mac = new URLSearchParams(location.search).has("mac");
let topFor = null; // the receipt last scrolled to its top
if (mac) {
  document.body.classList.add("mac");
  host.ringHere = false;
  report = () => { if (shown) window.webkit?.messageHandlers?.derby?.postMessage({ height: Math.ceil(document.querySelector("#page").getBoundingClientRect().height) }); };
  new ResizeObserver(report).observe(document.querySelector("#page"));
}
widget = createWidget({ root: $("#widget"), overlay: $("#overlay"), toastDock: $("#toasts"), live: $("#live"), store, host });

/* ?handoff=<lane id>: the Mac app's Handoff button opens this page straight into the handoff editor for that chat.
   Waits for the hub's state to arrive, then drops the parameter so a reload doesn't reopen it. */
const handoffFor = new URLSearchParams(location.search).get("handoff");
if (handoffFor) {
  // Only the handoff on this page: no lawn behind it (Cathy, Dec 4: "why is handoff taking us to this old screen")
  const st = document.createElement("style");
  st.textContent = `#widget, #foot, #note { display: none !important; }
    #overlay { position: static; }
    #overlay .scrim { position: static; background: none; display: block; padding: 0; overflow: visible; }
    #overlay .sheet { max-width: none; max-height: none; overflow: visible; border: 0; box-shadow: none; border-radius: 0; padding: 16px; }`;
  // (max-height: none: the Mac window starts small and grows to the height the page reports, so the sheet can't be
  // capped by the window's own height)
  document.head.appendChild(st);
  $("#page").appendChild($("#overlay")); // the Mac window fits #page's height, so the handoff has to be inside it
  (async () => {
    for (let i = 0; i < 50 && !store.lane(handoffFor); i++) await new Promise((r) => setTimeout(r, 100));
    const q = new URLSearchParams(location.search); q.delete("handoff");
    history.replaceState(null, "", location.pathname + (q.toString() ? "?" + q : ""));
    if (store.lane(handoffFor)) widget.handoff(handoffFor);
    else widget.toast("Derby can't find that chat any more");
    // In the Mac app this page is only the handoff: when its sheet closes (Done, Esc, Cancel), tell the app to go
    // back, instead of leaving a second copy of the whole lawn showing (Dec 4 recording).
    const ov = $("#overlay"), tell = () => window.webkit?.messageHandlers?.derby?.postMessage({ handoffClosed: true });
    if (!store.lane(handoffFor)) return tell();
    new MutationObserver(() => { if (ov.children.length) ready(true); else tell(); }).observe(ov, { childList: true });
    if (ov.children.length) ready(true);
  })();
}

const NAME = { claude: "Claude", chatgpt: "ChatGPT", grok: "Grok" };
const ago = (t) => { const s = Math.round((Date.now() - t) / 1000); return s < 60 ? "just now" : s < 3600 ? Math.round(s / 60) + " min ago" : "over an hour ago"; };
/* Status line: what the hub has heard from each source, so a missing row can be explained. */
function status() {
  const { browser: b, claudeCode: c } = live.sources();
  let br;
  if (!b) br = "Browser: no word from the Derby extension yet. Is it installed? Reload your chat tab after installing.";
  else if (b.site && !b.onChat && !b.found.users && !b.found.replies) br = `Browser: the extension is on ${NAME[b.site] || b.host} (${ago(b.at)}). Open a chat there and send a message.`;
  else if (b.site && !b.found.users && !b.found.replies) br = `Browser: the extension is on ${NAME[b.site] || b.host} (${ago(b.at)}) but can't find your messages on that page. Derby's guess at that site's page is wrong.`;
  else if (b.site) br = `Browser: reading ${NAME[b.site] || b.host}, ${b.found.users} of your messages found (${ago(b.at)}).`;
  else br = `Browser: extension connected (${ago(b.at)}).`;
  const cc = c ? `Claude Code: last heard ${ago(c.at)}.` : "Claude Code: no word yet. Did you run the hook installer and start a new Claude Code session?";
  $("#note").textContent = br + " " + cc;
}
setInterval(() => mode === "live" && status(), 5000);

function foot() {
  if (mode === "live") status();
  const has = mode === "live" && (rowsOf(store.state()).length || (store.state().held || []).length);
  // "Start Claude Code with the project's last handoff" lives only in Settings (right-click the horse) now: it's set
  // once, so it doesn't belong under the lawn (Cathy, Dec 4)
  $("#foot").innerHTML = has ? Derby.Button({ label: "End session", variant: "quiet", attrs: ' data-act="endall"' }) : "";
}
$("#foot").addEventListener("click", async (e) => {
  const act = e.target.closest("[data-act]")?.dataset.act;
  if (act === "endall") { await store.do("endSession"); widget.render(); foot(); }
});
addEventListener("pointerdown", () => unlockBell(), { once: true });
foot();
