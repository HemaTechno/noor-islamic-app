// Generates the app's launcher icon variants (four colourways) as adaptive icons in
// the prayer module's res, so activity-alias entries can point at them and the user
// can switch the icon from settings. Nothing here is a binary committed to git: the
// CI runs this before the Android build.
import sharp from 'sharp';
import { mkdirSync, readFileSync, writeFileSync, existsSync } from 'node:fs';
import path from 'node:path';

const RES = 'modules/baseera-prayer/android/src/main/res';
const LOGO = Buffer.from(readFileSync('assets/b64/logo.txt', 'utf8').trim(), 'base64');

const VARIANTS = [
  { id: 'a', bg: '#06201C', mark: '#F7F5EC' }, // default: cream mark on the app's deep green
  { id: 'b', bg: '#0A1530', mark: '#4FE3BF' }, // mint on navy
  { id: 'c', bg: '#000000', mark: '#E8C87A' }, // gold on black
  { id: 'd', bg: '#F7F5EC', mark: '#0B3B35' }, // deep green on cream
];
const DENS = [['mdpi', 1], ['hdpi', 1.5], ['xhdpi', 2], ['xxhdpi', 3], ['xxxhdpi', 4]];

// A solid silhouette of the mark, the way the notification icon is built: the dark
// pixels of the artwork become the mark colour, everything else goes transparent.
async function silhouette(size) {
  const { data, info } = await sharp(LOGO)
    .trim()
    .resize(Math.round(size * 0.86), Math.round(size * 0.86), { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 0 } })
    .ensureAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true });
  const out = Buffer.alloc(data.length);
  for (let i = 0; i < data.length; i += 4) {
    const lum = 0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
    const on = data[i + 3] > 60 && lum < 150;
    out[i + 3] = on ? 255 : 0;
  }
  return { raw: out, width: info.width, height: info.height };
}

const hex = (h) => {
  const s = h.replace('#', '');
  return { r: parseInt(s.slice(0, 2), 16), g: parseInt(s.slice(2, 4), 16), b: parseInt(s.slice(4, 6), 16), alpha: 1 };
};

for (const v of VARIANTS) {
  const xmlDir = path.join(RES, 'mipmap-anydpi-v26');
  mkdirSync(xmlDir, { recursive: true });
  writeFileSync(
    path.join(xmlDir, `ic_baseera_${v.id}.xml`),
    `<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
  <background android:drawable="@color/ic_baseera_${v.id}_bg" />
  <foreground android:drawable="@mipmap/ic_baseera_${v.id}_fg" />
</adaptive-icon>
`
  );

  for (const [density, scale] of DENS) {
    const dir = path.join(RES, `mipmap-${density}`);
    mkdirSync(dir, { recursive: true });
    const fgPx = Math.round(108 * scale);
    const markPx = Math.round(fgPx * 0.62);
    const sil = await silhouette(markPx);
    const mark = await sharp(sil.raw, { raw: { width: sil.width, height: sil.height, channels: 4 } })
      .composite([
        {
          input: { create: { width: sil.width, height: sil.height, channels: 4, background: hex(v.mark) } },
          blend: 'in',
        },
      ])
      .png()
      .toBuffer();
    // foreground layer: transparent 108dp canvas, the mark centred
    await sharp({ create: { width: fgPx, height: fgPx, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: mark, gravity: 'center' }])
      .png()
      .toFile(path.join(dir, `ic_baseera_${v.id}_fg.png`));

    // legacy (pre-Android 8) icon: the mark on a filled square
    const legPx = Math.round(48 * scale);
    const legMark = await sharp(mark).resize(Math.round(legPx * 0.66)).png().toBuffer();
    await sharp({ create: { width: legPx, height: legPx, channels: 4, background: hex(v.bg) } })
      .composite([{ input: legMark, gravity: 'center' }])
      .png()
      .toFile(path.join(dir, `ic_baseera_${v.id}.png`));
  }
}

// background colours for the adaptive layers
const colorsDir = path.join(RES, 'values');
mkdirSync(colorsDir, { recursive: true });
const colorsFile = path.join(colorsDir, 'ic_baseera_colors.xml');
const body = VARIANTS.map((v) => `  <color name="ic_baseera_${v.id}_bg">${v.bg}</color>`).join('\n');
writeFileSync(colorsFile, `<?xml version="1.0" encoding="utf-8"?>\n<resources>\n${body}\n</resources>\n`);

console.log(`launcher icons: ${VARIANTS.length} variants x ${DENS.length} densities`);
if (!existsSync(path.join(RES, 'mipmap-xxxhdpi', 'ic_baseera_a_fg.png'))) process.exit(1);
