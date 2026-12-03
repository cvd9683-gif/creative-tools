const { chromium } = require("playwright");
(async () => { const out = process.argv[2];

const b = await chromium.launch(); const p = await b.newPage({ viewport:{width:900,height:700}, deviceScaleFactor:2 });
for (const look of ["carn","calm","mix"]) {
  await p.goto(`file://${process.cwd()}/looks.html?look=${look}`); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(300);
  const el = await p.$("body"); const bb = await p.evaluate(() => ({w: document.querySelector(".board").scrollWidth, h: document.body.scrollHeight}));
  await p.setViewportSize({width: bb.w, height: bb.h});
  await p.screenshot({ path: `${out}/derby-look-${look}.png`, fullPage:true });
}
await b.close();
})();
