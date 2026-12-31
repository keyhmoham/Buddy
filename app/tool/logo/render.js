// Draws Tooti's icon (a parrot, in the app's blue) and writes every size the
// app, the web build and the landing page use, and the pictures of the launch
// screens. The app itself draws the same lines (lib/src/shared/brand).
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
<linearGradient id="blue" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3f93f5"/><stop offset="1" stop-color="#1857c8"/></linearGradient>
<linearGradient id="gold" gradientUnits="userSpaceOnUse" x1="0" y1="250" x2="0" y2="480"><stop offset="0" stop-color="#ffd84a"/><stop offset="1" stop-color="#f6ad1b"/></linearGradient>
<linearGradient id="wing" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1f7de8"/><stop offset=".6" stop-color="#1498d6"/><stop offset="1" stop-color="#16b9c4"/></linearGradient>
<linearGradient id="tail" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1f6fe0"/><stop offset="1" stop-color="#16b9c4"/></linearGradient>
<linearGradient id="beak" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4a5568"/><stop offset="1" stop-color="#262d3a"/></linearGradient>
</defs>
<path d="M130 400C104 450 92 510 80 580L196 540C214 490 212 440 196 396Z" fill="url(#tail)"/>
<path d="M214 124C176 96 126 84 74 100C112 108 140 126 154 150Z" fill="url(#blue)"/>
<clipPath id="shape"><ellipse cx="226" cy="360" rx="140" ry="122"/><circle cx="250" cy="228" r="134"/></clipPath>
<ellipse cx="226" cy="360" rx="140" ry="122" fill="url(#blue)"/>
<circle cx="250" cy="228" r="134" fill="url(#blue)"/>
<g clip-path="url(#shape)"><ellipse cx="318" cy="372" rx="96" ry="140" fill="url(#gold)"/><ellipse cx="318" cy="300" rx="60" ry="46" fill="url(#gold)"/><ellipse cx="322" cy="96" rx="70" ry="38" fill="#3fbf6a"/></g>
<path d="M150 318C214 296 304 336 296 408C238 444 162 408 140 350Z" fill="url(#wing)"/>
<path d="M172 356C214 344 258 364 268 396M178 380C212 372 244 384 256 406" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="6" stroke-linecap="round"/>
<ellipse cx="294" cy="212" rx="50" ry="45" fill="#fff"/>
<path d="M262 226c14 8 30 10 46 6M266 240c14 8 28 8 42 2" fill="none" stroke="#1857c8" stroke-opacity=".35" stroke-width="4" stroke-linecap="round"/>
<path d="M330 156C410 142 468 196 454 266C448 296 424 314 396 306C402 286 392 268 368 262C346 256 332 248 326 238Z" fill="url(#beak)"/>
<path d="M330 156C380 150 424 170 440 204C410 186 366 184 330 196Z" fill="#fff" opacity=".22"/>
<path d="M330 262C362 262 392 272 396 298C370 304 344 292 332 274Z" fill="#1c222d"/>
<ellipse cx="268" cy="248" rx="20" ry="11" fill="#ff9a92" opacity=".75"/>
<g class="eye"><circle cx="296" cy="204" r="17" fill="#0e2a47"/><circle cx="302" cy="198" r="6" fill="#fff"/></g>`;
const grad = `<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${BLUE[0]}"/><stop offset="1" stop-color="${BLUE[1]}"/></linearGradient>`;
// scale/shift place the bird; 'round' clips the tile, 'bg'/'fg' draw one layer.
const svg = ({ round = 112, scale = 1, dx = 10, dy = 14, layer = 'all' } = {}) => {
  const cx = 256, cy = 256;
  const t = `translate(${cx + (dx - cx) * scale + 0} ${cy + (dy - cy) * scale}) scale(${scale})`;
  const b = layer === 'fg' ? '' : `<rect width="512" height="512" fill="url(#g)"/>`;
  const f = layer === 'bg' ? '' : `<g transform="translate(${(1 - scale) * 256 + dx * scale} ${(1 - scale) * 256 + dy * scale}) scale(${scale})">${bird()}</g>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>${grad}<clipPath id="c"><rect width="512" height="512" rx="${round}"/></clipPath></defs><g clip-path="url(#c)">${b}${f}</g></svg>`;
};
// The bird in its disc, as the launch screens and the app's splash show it (BirdOnDisc): a disc 176 wide in the
// middle of [canvas]; 0 leaves the disc to the page.
const DISC = 176;
const inDisc = (canvas) => {
  const side = canvas || DISC, at = (side - DISC) / 2, s = DISC / 512;
  const disc = canvas ? `<circle cx="${side / 2}" cy="${side / 2}" r="${DISC / 2}" fill="url(#g)"/>` : '';
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${side} ${side}"><defs>${grad}<clipPath id="c"><circle cx="${side / 2}" cy="${side / 2}" r="${DISC / 2}"/></clipPath></defs>${disc}<g clip-path="url(#c)"><g transform="translate(${at} ${at}) scale(${s}) translate(-40.96 0) scale(1.08) translate(10 14)"><g class="bird">${bird()}</g></g></g></svg>`;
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
  // A tenth of the size of a PNG, with the same see-through corners.
  const webp = async (s, size, file) => {
    const page = await browser.newPage();
    const data = await page.evaluate(async ([s, size]) => {
      const image = new Image(size, size);
      image.src = 'data:image/svg+xml,' + encodeURIComponent(s.replace('<svg', `<svg width="${size}" height="${size}"`));
      await image.decode();
      const canvas = Object.assign(document.createElement('canvas'), { width: size, height: size });
      canvas.getContext('2d').drawImage(image, 0, 0);
      return canvas.toDataURL('image/webp', 0.95).split(',')[1];
    }, [s, size]);
    fs.writeFileSync(out(file), Buffer.from(data, 'base64'));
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
  // Launch screens: Android 12 shows a circle of 192 in a picture of 288 dp; older ones and iOS the same picture.
  for (const [d, k] of Object.entries({ hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 })) {
    await webp(inDisc(288), 288 * k, `${res}/drawable-${d}/launch_logo.webp`);
  }
  for (const [n, k] of Object.entries({ '': 1, '@2x': 2, '@3x': 3 })) {
    await png(inDisc(DISC), DISC * k, `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage${n}.png`);
  }
  // The web splash has the drawing itself: it is there with the page, and it moves.
  const page = out('web/index.html');
  const lines = inDisc(0).replace('<svg ', '<svg aria-hidden="true" ').replace(/\n\s*/g, '');
  fs.writeFileSync(page, fs.readFileSync(page, 'utf8').replace(/<!-- bird -->[^]*<!-- \/bird -->/, `<!-- bird -->${lines}<!-- /bird -->`));
  await browser.close();
})();
