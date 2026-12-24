// Renders each job's HTML to a vector PDF (links stay clickable) and page 1 to a PNG.
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const jobs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const b = await chromium.launch();
  for (const j of jobs) {
    const p = await b.newPage();
    await p.goto('file://' + j.html);
    await p.evaluate(() => document.fonts.ready);
    await p.pdf({ path: j.pdf, width: j.w + 'in', height: j.h + 'in', printBackground: true, preferCSSPageSize: true });
    if (j.png) {
      const cssW = j.w * 96, cssH = j.h * 96;
      const q = await b.newPage({ viewport: { width: Math.round(cssW), height: Math.round(cssH) },
                                  deviceScaleFactor: j.px / cssW });
      await q.goto('file://' + j.html);
      await q.evaluate(() => document.fonts.ready);
      await q.screenshot({ path: j.png, clip: { x: 0, y: 0, width: Math.round(cssW), height: Math.round(cssH) } });
      await q.close();
    }
    await p.close();
  }
  await b.close();
})();
