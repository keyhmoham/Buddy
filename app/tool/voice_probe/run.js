// node tool/voice_probe/run.js old|new [clips]  -- plays the clips through the probe page and reports, per audio element,
// how much of each clip was played before it ended or was cut off.
const { chromium } = require('playwright');
(async () => {
  const which = process.argv[2] || 'new', n = process.argv[3] || '6';
  const b = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
  const p = await b.newPage();
  const logs = [];
  p.on('console', (m) => logs.push(m.text()));
  await p.addInitScript(() => {
    window.__media = [];
    const proto = HTMLMediaElement.prototype;
    const origPlay = proto.play;
    proto.play = function () {
      const rec = { t: performance.now(), src: (this.currentSrc || this.src || '').slice(0, 30), starts: this.currentTime };
      window.__media.push(rec);
      this.addEventListener('ended', () => { rec.ended = true; rec.at = this.currentTime; rec.dur = this.duration; }, { once: true });
      this.addEventListener('pause', () => { if (!rec.ended) { rec.pausedAt = this.currentTime; rec.dur = this.duration; } });
      return origPlay.apply(this, arguments);
    };
  });
  await p.goto(`http://localhost:9101/index.html?p=${which}&n=${n}`);
  await p.waitForFunction(() => true);
  await p.waitForTimeout(4000);
  await p.mouse.click(50, 50);
  const t0 = Date.now();
  while (!logs.some((l) => l === 'ALLDONE') && Date.now() - t0 < 60000) await p.waitForTimeout(250);
  const media = await p.evaluate(() => window.__media);
  console.log(which, 'wall', ((Date.now() - t0) / 1000).toFixed(1), 's; logs:', logs.filter((l) => /SAID|FAIL|ALLDONE/.test(l)).join(' | '));
  for (const m of media) console.log(' ', JSON.stringify({ ended: !!m.ended, at: m.at && +m.at.toFixed(2), pausedAt: m.pausedAt && +m.pausedAt.toFixed(2), dur: m.dur && +m.dur.toFixed(2) }));
  await b.close();
})();
