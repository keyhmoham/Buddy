const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  p.on('console', m => console.log('console:', m.text()));
  p.on('pageerror', e => console.log('pageerror:', e.message));
  await p.goto('http://localhost:8765/index.html'); // file: origin
  await p.waitForTimeout(4000);
  console.log(await p.evaluate(() => document.body.innerText));
  await b.close();
})();
