/* What chatgpt.com's chat page looks like, for content/core.js.
   First selector in each list: seen on Cathy's ChatGPT in Arc, Dec 3 2026, while a reply was being written (TESTING.md).
   The older ones stay as fallbacks. Not yet seen: the page at rest, and a long chat (ChatGPT only draws the turns on
   screen, so a long chat may show fewer of your messages than you sent). */
window.__derbySite = {
  service: "chatgpt", name: "ChatGPT",
  // /c/<id>, and chats inside a custom GPT or project: /g/<gpt>/c/<id>
  isChat: (path) => /(^|\/)(c|work)\/[\w-]+/.test(path),
  titleSuffix: /\s*[-–|]\s*ChatGPT\s*$/i,
  SEL: {
    user: ['[data-user-message-bubble="true"]', '[data-message-author-role="user"]', 'article[data-turn="user"]', '[data-testid^="conversation-turn"] [data-message-author-role="user"]'],
    reply: ['[data-chatgpt-assistant-response]', '[data-markdown-text-style="assistant-message"]', '[data-message-author-role="assistant"]', 'article[data-turn="assistant"]'],
    working: ['button[aria-label="Stop"]', '[data-talvt-turn-state="in_progress"]', 'button[data-testid="stop-button"]', 'button[aria-label="Stop streaming"]', 'button[aria-label^="Stop"]'],
    status: ['[data-testid*="status"]', '.loading-shimmer'],
  },
};
