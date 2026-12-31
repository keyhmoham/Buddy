// Draws Tooti's icon (a parrot, in the app's blue) and writes every size the
// app, the web build and the landing page use.
//   NODE_PATH=$(npm root -g) node tool/logo/render.js        (needs playwright)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const APP = path.resolve(__dirname, '../..');

const BLUE = ['#eaf4fe', '#cfe4fa']; // light blue tile
const BODY = '#1976d2';
const WING_PATH = 'M150 318C214 296 304 336 296 408C238 444 162 408 140 350Z';
const bird = () => `
<defs>
<linearGradient id="all" gradientUnits="userSpaceOnUse" x1="0" y1="94" x2="0" y2="482"><stop offset="0" stop-color="#2f6df0"/><stop offset=".3" stop-color="#1fa8ee"/><stop offset=".52" stop-color="#22c9a8"/><stop offset=".74" stop-color="#ffd23d"/><stop offset="1" stop-color="#ff8f3a"/></linearGradient>
<linearGradient id="crest" x1="1" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#7a4df0"/><stop offset=".5" stop-color="#e545a8"/><stop offset="1" stop-color="#ff8f3a"/></linearGradient>
<linearGradient id="wing" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#8a5cf6"/><stop offset="1" stop-color="#3a3fd0"/></linearGradient>
<clipPath id="tailc"><path d="M130 400C104 450 92 510 80 580L196 540C214 490 212 440 196 396Z"/></clipPath>
</defs>
<g clip-path="url(#tailc)"><rect x="60" y="380" width="170" height="60" fill="#e545a8"/><rect x="60" y="440" width="170" height="50" fill="#7a4df0"/><rect x="60" y="490" width="170" height="100" fill="#2f6df0"/></g>
<path d="M214 124C176 96 126 84 74 100C112 108 140 126 154 150Z" fill="url(#crest)"/>
<ellipse cx="226" cy="360" rx="140" ry="122" fill="url(#all)"/>
<circle cx="250" cy="228" r="134" fill="url(#all)"/>
<path d="M150 318C214 296 304 336 296 408C238 444 162 408 140 350Z" fill="url(#wing)"/>
<path d="M170 352C214 340 262 362 270 398" fill="none" stroke="#fff" stroke-opacity=".45" stroke-width="7" stroke-linecap="round"/>
<path d="M330 156C410 142 468 196 454 266C448 296 424 314 396 306C402 286 392 268 368 262C346 256 332 248 326 238Z" fill="#ff6b4a"/>
<path d="M330 156C380 150 424 170 440 204C410 186 366 184 330 196Z" fill="#ff9a7a" opacity=".9"/>
<path d="M330 262C362 262 392 272 396 298C370 304 344 292 332 274Z" fill="#d94a2c"/>
<ellipse cx="262" cy="262" rx="26" ry="16" fill="#ff7aa8" opacity=".85"/>
<circle cx="296" cy="204" r="26" fill="#fff"/><circle cx="296" cy="204" r="17" fill="#0e2a47"/><circle cx="302" cy="198" r="6" fill="#fff"/>`;
const grad = `<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${BLUE[0]}"/><stop offset="1" stop-color="${BLUE[1]}"/></linearGradient>`;
// scale/shift place the bird; 'round' clips the tile, 'bg'/'fg' draw one layer.
const svg = ({ round = 112, scale = 1, dx = 10, dy = 14, layer = 'all' } = {}) => {
  const cx = 256, cy = 256;
  const t = `translate(${cx + (dx - cx) * scale + 0} ${cy + (dy - cy) * scale}) scale(${scale})`;
  const b = layer === 'fg' ? '' : `<rect width="512" height="512" fill="url(#g)"/>`;
  const f = layer === 'bg' ? '' : `<g transform="translate(${(1 - scale) * 256 + dx * scale} ${(1 - scale) * 256 + dy * scale}) scale(${scale})">${bird()}</g>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>${grad}<clipPath id="c"><rect width="512" height="512" rx="${round}"/></clipPath></defs><g clip-path="url(#c)">${b}${f}</g></svg>`;
};
const out = (p) => { const f = path.join(APP, p); fs.mkdirSync(path.dirname(f), { recursive: true }); return f; };

(async () => {
  const browser = await chromium.launch();
  const png = async (s, size, file, opaque = false) => {
    const page = await browser.newPage({ viewport: { width: size, height: size } });
    await page.setContent(`<body style="margin:0;background:${opaque ? '#eaf4fe' : 'transparent'}">${s.replace('<svg', `<svg width="${size}" height="${size}"`)}`);
    await page.screenshot({ path: out(file), omitBackground: !opaque });
    await page.close();
  };
  const tile = svg(), square = svg({ round: 0 });
  const maskable = svg({ round: 0, scale: 0.8 });
  fs.mkdirSync(path.join(APP, 'assets/brand'), { recursive: true });
  fs.writeFileSync(out('assets/brand/tooti_icon.svg'), tile);
  fs.writeFileSync(out('assets/brand/tooti_icon_square.svg'), square);
  // Web, landing page.
  await png(tile, 512, 'web/icons/Icon-512.png');
  await png(tile, 192, 'web/icons/Icon-192.png');
  await png(maskable, 512, 'web/icons/Icon-maskable-512.png', true);
  await png(maskable, 192, 'web/icons/Icon-maskable-192.png', true);
  for (const f of ['web/favicon.png', 'landing/favicon.png']) await png(tile, 64, f);
  await png(tile, 180, 'landing/apple-touch-icon.png');
  // iOS: full square, no transparency (the system rounds it).
  const ios = path.join(APP, 'ios/Runner/Assets.xcassets/AppIcon.appiconset');
  for (const f of fs.readdirSync(ios).filter((n) => n.endsWith('.png'))) {
    const m = f.match(/Icon-App-([\d.]+)x[\d.]+@(\d)x/);
    const size = Math.round(parseFloat(m[1]) * parseInt(m[2]));
    await png(square, size, `ios/Runner/Assets.xcassets/AppIcon.appiconset/${f}`, true);
  }
  // Android: legacy icon and the adaptive layers (bird inside the 66% safe zone).
  const dens = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
  const res = 'android/app/src/main/res';
  for (const [d, px] of Object.entries(dens)) {
    await png(tile, px, `${res}/mipmap-${d}/ic_launcher.png`);
    await png(svg({ round: 0, layer: 'bg' }), px * 108 / 48, `${res}/mipmap-${d}/ic_launcher_background.png`, true);
    await png(svg({ round: 0, layer: 'fg', scale: 0.7 }), px * 108 / 48, `${res}/mipmap-${d}/ic_launcher_foreground.png`);
  }
  fs.mkdirSync(path.join(APP, res, 'mipmap-anydpi-v26'), { recursive: true });
  fs.writeFileSync(out(`${res}/mipmap-anydpi-v26/ic_launcher.xml`), `<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
`);
  await browser.close();
})();
