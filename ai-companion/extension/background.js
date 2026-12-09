/* Derby service worker. Owns the session and saves it to chrome.storage.local (MV3 workers restart, so storage is the
   source of truth). Sets the toolbar badge, rings the bell when the panel is closed, and ends rows when tabs close. */
import { Session } from "./shared/session.js";
import { rowsOf } from "./shared/model.js";
import { hubPost, hubUp, HUB } from "./shared/hub.js";

let session = null;
let panelPorts = 0;
const prevStates = new Map();

const ready = (async () => {
  const { derby } = await chrome.storage.local.get("derby");
  session = new Session(derby || null, { onChange: () => {} });
  if (session.rollover()) await chrome.storage.local.set({ derby: session.s }); // a new Derby day (4 am)
  session.s.lanes.forEach((l) => prevStates.set(l.id, l.state));
  updateBadge();
})();

async function save() {
  await chrome.storage.local.set({ derby: session.s });
  updateBadge();
  bellIfNeeded();
}

function updateBadge() {
  const s = session.s;
  const waiting = rowsOf(s).filter((l) => l.state === "your_turn").length;
  chrome.action.setBadgeText({ text: s.badge && waiting ? String(waiting).slice(0, 4) : "" });
  chrome.action.setBadgeBackgroundColor({ color: "#f2b705" });
  chrome.action.setBadgeTextColor && chrome.action.setBadgeTextColor({ color: "#1b1a17" });
  chrome.action.setTitle({ title: waiting ? "Derby: " + waiting + (waiting === 1 ? " chat" : " chats") + " waiting" : "Derby" });
}

/* The panel rings the bell itself when it's open. When it's closed, ring from an offscreen document. */
async function bellIfNeeded() {
  let finished = false;
  for (const l of rowsOf(session.s)) {
    if (prevStates.get(l.id) === "working" && l.state === "your_turn") finished = true;
    prevStates.set(l.id, l.state);
  }
  if (!finished || session.s.muted || panelPorts > 0) return;
  try {
    const has = await chrome.offscreen.hasDocument?.();
    if (!has) await chrome.offscreen.createDocument({ url: "offscreen.html", reasons: ["AUDIO_PLAYBACK"], justification: "Ring Derby's finish bell when a chat is ready." });
    chrome.runtime.sendMessage({ type: "ring" });
  } catch (e) { /* the badge and the row still show it */ }
}

chrome.runtime.onConnect.addListener((port) => {
  if (port.name !== "panel") return;
  panelPorts += 1;
  port.onDisconnect.addListener(() => (panelPorts -= 1));
});

chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  (async () => {
    await ready;
    if (msg.type === "chat" && sender.tab) {
      const tabId = sender.tab.id;
      if (jumping.has(tabId)) return reply({ ok: true }); // a tab Derby is about to close (see "Open from the Mac" below)
      // this tab moved on to another chat: its old row ends (receipt waits in the slot)
      session.s.lanes.filter((l) => l.tabId === tabId && l.key !== msg.key && l.key !== (msg.update || {}).prevKey).forEach((l) => session.end(l.id, { tabClosed: true }));
      const u = Object.assign({ service: "claude" }, msg.update, { tabId }) // each site reader sends its own service;
      // ChatGPT keeps only the turns near the screen in the page (Dec 8: 5 of Cathy's messages, then 4 after scrolling),
      // so the message count read off the page can stay flat while you send. A reply starting means you sent one.
      const prev = session.s.lanes.find((l) => l.key === msg.key);
      if (prev && u.state === "working" && prev.state !== "working" && (u.userMessageCount || 0) <= prev.sent) u.userMessageCount = prev.sent + 1;
      const lane = session.updateChat(msg.key, u);
      // also send it to the Derby hub, if it's running, so browser chats share one lawn with Claude Code and desktop apps
      hubPost("/api/chat", { key: msg.key, update: u, surface: "browser" });
      // looking at the tab counts as seeing the reply
      if (lane && u.tabFocused && lane.state === "your_turn") session.seen(lane.id);
      await save();
      return reply({ ok: true });
    }
    if (msg.type === "hello" && sender.tab) {
      hubPost("/api/hello", { site: msg.site, host: msg.host, onChat: msg.onChat, found: msg.found, probe: msg.probe });
      return reply({ ok: true });
    }
    if (msg.type === "do") {
      const fn = session[msg.action];
      if (typeof fn !== "function") return reply({ ok: false });
      const out = fn.apply(session, msg.args || []);
      await save();
      return reply({ ok: true, lane: out && out.id ? out : undefined });
    }
    if (msg.type === "open") {
      const lane = session.lane(msg.laneId);
      if (!lane) return reply({ ok: false });
      try {
        const tab = await chrome.tabs.get(lane.tabId);
        await chrome.tabs.update(tab.id, { active: true });
        await chrome.windows.update(tab.windowId, { focused: true });
      } catch (e) {
        if (lane.chatUrl) await chrome.tabs.create({ url: lane.chatUrl });
      }
      return reply({ ok: true });
    }
    if (msg.type === "openTab") {
      // from the panel while it shows the hub: the lane ids are the hub's, so open by tab or address
      try {
        const tab = await chrome.tabs.get(msg.tabId);
        await chrome.tabs.update(tab.id, { active: true });
        await chrome.windows.update(tab.windowId, { focused: true });
      } catch (e) {
        if (msg.chatUrl && /^https:\/\/(claude\.ai|chatgpt\.com|grok\.com)\//.test(msg.chatUrl)) await chrome.tabs.create({ url: msg.chatUrl });
      }
      return reply({ ok: true });
    }
    if (msg.type === "transcript") {
      // fresh text from the open tab; falls back to the copy Derby kept
      const lane = session.lane(msg.laneId);
      if (!lane) return reply(null);
      try {
        const r = await chrome.tabs.sendMessage(lane.tabId, { type: "transcript" });
        if (r && r.turns && r.turns.length) { lane.turns = r.turns; await save(); }
      } catch (e) { /* tab closed: use the stored copy */ }
      return reply(lane);
    }
    reply(null);
  })();
  return true; // keep the channel open for the async reply
});

/* Open from the Mac: Derby for Mac can't reach into the browser, so it opens the chat's address with #derby-open on
   the end. If that chat is already open in a tab, this goes to that tab and closes the new one; if not, the new tab
   stays, without the marker. Only claude.ai, chatgpt.com and grok.com addresses (host permissions). */
const JUMP = "#derby-open";
const jumping = new Set();
const bare = (u) => String(u || "").split("#")[0].replace(/\/$/, "");
async function jumpFrom(tab, url) {
  if (!url || !url.endsWith(JUMP) || jumping.has(tab.id)) return;
  jumping.add(tab.id);
  try {
    const want = bare(url);
    const all = await chrome.tabs.query({ url: ["https://claude.ai/*", "https://chatgpt.com/*", "https://grok.com/*"] });
    const have = all.find((t) => t.id !== tab.id && bare(t.url) === want);
    if (have) {
      await chrome.tabs.update(have.id, { active: true });
      await chrome.windows.update(have.windowId, { focused: true });
      await chrome.tabs.remove(tab.id);
      return; // stays in `jumping`, so its close doesn't end the chat
    }
    await chrome.tabs.update(tab.id, { url: want });
  } catch (e) { /* tab already gone */ }
  jumping.delete(tab.id);
}
chrome.tabs.onCreated.addListener((tab) => jumpFrom(tab, tab.pendingUrl || tab.url));
chrome.tabs.onUpdated.addListener((tabId, info, tab) => { if (info.url) jumpFrom(tab, info.url); });

chrome.tabs.onRemoved.addListener(async (tabId) => {
  if (jumping.delete(tabId)) return; // a duplicate tab Derby closed itself
  await ready;
  const lanes = session.s.lanes.filter((l) => l.tabId === tabId);
  if (!lanes.length) return;
  lanes.forEach((l) => session.end(l.id, { tabClosed: true }));
  hubPost("/api/closed", { keys: lanes.map((l) => l.key) });
  await save();
});

chrome.runtime.onInstalled.addListener((d) => {
  chrome.sidePanel?.setPanelBehavior({ openPanelOnActionClick: true }); // Arc and some Chromium browsers have no side panel
  if (d.reason === "install") chrome.tabs.create({ url: chrome.runtime.getURL("pages/onboarding.html") });
  // Chat tabs that were already open still run the old page reader, which goes quiet once the extension is
  // installed or reloaded (Cathy, Dec 8: ChatGPT never showed until the tab was reloaded). Start the reader in them now.
  for (const cs of chrome.runtime.getManifest().content_scripts || []) {
    chrome.tabs.query({ url: cs.matches }, (tabs) => {
      for (const t of tabs || []) chrome.scripting?.executeScript({ target: { tabId: t.id }, files: cs.js }).catch(() => {});
    });
  }
});
chrome.runtime.onStartup.addListener(() => chrome.sidePanel?.setPanelBehavior({ openPanelOnActionClick: true }));

/* Browsers without a side panel (Arc): clicking the toolbar icon opens Derby in its own small window instead,
   or brings that window forward if it's already open. */
let derbyWindowId = null;
chrome.action.onClicked.addListener(async () => {
  if (chrome.sidePanel) return; // Chrome opens the side panel itself
  if (derbyWindowId != null) {
    try { await chrome.windows.update(derbyWindowId, { focused: true }); return; } catch (e) { derbyWindowId = null; }
  }
  // with the hub running, show its lawn (every source, plus the status line); otherwise the extension's own
  const url = (await hubUp()) ? HUB + "/" : chrome.runtime.getURL("widget/panel.html");
  const w = await chrome.windows.create({ url, type: "popup", width: 420, height: 640 });
  derbyWindowId = w.id;
});
chrome.windows.onRemoved.addListener((id) => { if (id === derbyWindowId) derbyWindowId = null; });
