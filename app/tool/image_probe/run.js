const { chromium } = require('playwright');
(async () => {
  const [mode, n] = [process.argv[2], process.argv[3] || '60'];
  const b = await chromium.launch({ args: ['--no-sandbox'] });
  const p = await b.newPage();
  const ok = new Set(), bad = [];
  p.on('console', m => { const t = m.text(); let r;
    if ((r = /PROBE LOADED (\d+)/.exec(t))) ok.add(+r[1]);
    else if (/PROBE FAILED/.test(t)) bad.push(t.slice(0, 160)); });
  await p.goto(`http://127.0.0.1:9100/?node=${encodeURIComponent('http://127.0.0.1:9101')}&n=${n}&mode=${mode}`);
  await p.waitForTimeout(15000);
  console.log(mode, 'loaded', ok.size, 'of', n, 'failed', bad.length, bad.slice(0, 2));
  await b.close();
})();
