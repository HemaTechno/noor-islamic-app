// Generates the app icons (no binary files needed in the repo).
import sharp from 'sharp';
import { mkdirSync } from 'node:fs';

mkdirSync('assets', { recursive: true });

const crescent = (cx, cy, r) => `
  <mask id="m${r}"><rect width="1024" height="1024" fill="white"/>
    <circle cx="${cx + r * 0.38}" cy="${cy - r * 0.08}" r="${r * 0.82}" fill="black"/></mask>
  <circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#gold)" mask="url(#m${r})"/>`;

const defs = `<defs>
  <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1F8A70"/><stop offset="1" stop-color="#0B2A25"/></linearGradient>
  <linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F3D77A"/><stop offset="1" stop-color="#C9A227"/></linearGradient>
</defs>`;

const star = (cx, cy, s) => {
  const pts = [];
  for (let i = 0; i < 10; i++) {
    const rr = i % 2 === 0 ? s : s * 0.42;
    const a = (Math.PI / 5) * i - Math.PI / 2;
    pts.push(`${(cx + rr * Math.cos(a)).toFixed(1)},${(cy + rr * Math.sin(a)).toFixed(1)}`);
  }
  return `<polygon points="${pts.join(' ')}" fill="url(#gold)"/>`;
};

const icon = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">${defs}
  <rect width="1024" height="1024" fill="url(#bg)"/>
  ${crescent(480, 520, 260)}
  ${star(690, 400, 70)}
</svg>`;

const fg = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">${defs}
  ${crescent(480, 520, 190)}
  ${star(650, 420, 52)}
</svg>`;

const bgOnly = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024"><defs>
  <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1F8A70"/><stop offset="1" stop-color="#0B2A25"/></linearGradient></defs>
  <rect width="1024" height="1024" fill="url(#bg)"/></svg>`;

await sharp(Buffer.from(icon)).png().toFile('assets/icon.png');
await sharp(Buffer.from(fg)).png().toFile('assets/adaptive-foreground.png');
await sharp(Buffer.from(bgOnly)).png().toFile('assets/adaptive-background.png');
await sharp(Buffer.from(fg)).resize(512, 512).png().toFile('assets/splash-icon.png');
console.log('Icons generated');

// status-bar icon (white crescent on transparent) and widget preview
const notif = `<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 1024 1024">
  <mask id="mm"><rect width="1024" height="1024" fill="white"/><circle cx="640" cy="470" r="330" fill="black"/></mask>
  <circle cx="480" cy="520" r="400" fill="white" mask="url(#mm)"/></svg>`;
await sharp(Buffer.from(notif)).png().toFile('assets/notification-icon.png');

const prev = `<svg xmlns="http://www.w3.org/2000/svg" width="640" height="220"><defs>
  <linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0B3B35"/><stop offset="1" stop-color="#0A1530"/></linearGradient></defs>
  <rect width="640" height="220" rx="40" fill="url(#g)" stroke="#ffffff" stroke-opacity="0.25"/>
  <text x="320" y="110" font-size="48" fill="#F7F5EC" text-anchor="middle" font-family="sans-serif">Asr  3:12</text>
  <text x="600" y="40" font-size="26" fill="#2FBF9B" text-anchor="end" font-family="sans-serif">Baseera</text></svg>`;
await sharp(Buffer.from(prev)).png().toFile('assets/widget-preview.png');
