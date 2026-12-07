// Generates the app icons (no binary files needed in the repo).
import sharp from 'sharp';
import { mkdirSync, readFileSync } from 'node:fs';

mkdirSync('assets', { recursive: true });

const BG = '#06201C';
const logo = Buffer.from(readFileSync('assets/b64/logo.txt', 'utf8').trim(), 'base64');
const place = async (size, inner, bg) => {
  const l = await sharp(logo).resize(inner, inner, { fit: 'inside' }).png().toBuffer();
  return sharp({ create: { width: size, height: size, channels: 4, background: bg } }).composite([{ input: l, gravity: 'center' }]).png();
};
await (await place(1024, 800, BG)).toFile('assets/icon.png');
await (await place(1024, 580, { r: 0, g: 0, b: 0, alpha: 0 })).toFile('assets/adaptive-foreground.png');
await sharp({ create: { width: 1024, height: 1024, channels: 4, background: BG } }).png().toFile('assets/adaptive-background.png');
await (await place(1024, 560, { r: 0, g: 0, b: 0, alpha: 0 })).toFile('assets/splash-icon.png');
console.log('Icons generated');

// status-bar / notification small icon: solid white silhouette of the dome logo (text knocked out)
{
  const { data, info } = await sharp(logo).trim().resize(96, 96, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 0 } }).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  for (let i = 0; i < data.length; i += 4) {
    const dark = data[i] < 110 && data[i + 3] > 128;
    data[i] = data[i + 1] = data[i + 2] = 255;
    data[i + 3] = dark ? 255 : 0;
  }
  const img = sharp(data, { raw: { width: info.width, height: info.height, channels: 4 } }).png();
  const buf = await img.toBuffer();
  await sharp(buf).toFile('assets/notification-icon.png');
  const dir = 'modules/baseera-prayer/android/src/main/res/drawable-xxhdpi';
  mkdirSync(dir, { recursive: true });
  await sharp(buf).toFile(dir + '/baseera_ic_notif.png');
}

const prev = `<svg xmlns="http://www.w3.org/2000/svg" width="640" height="220"><defs>
  <linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0B3B35"/><stop offset="1" stop-color="#0A1530"/></linearGradient></defs>
  <rect width="640" height="220" rx="40" fill="url(#g)" stroke="#ffffff" stroke-opacity="0.25"/>
  <text x="320" y="110" font-size="48" fill="#F7F5EC" text-anchor="middle" font-family="sans-serif">Asr  3:12</text>
  <text x="600" y="40" font-size="26" fill="#2FBF9B" text-anchor="end" font-family="sans-serif">Baseera</text></svg>`;
await sharp(Buffer.from(prev)).png().toFile('assets/widget-preview.png');
