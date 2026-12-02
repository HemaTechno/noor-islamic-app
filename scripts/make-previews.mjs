// Decodes the rendered widget picker previews into real drawables (Huawei ignores previewLayout).
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
const dir = 'modules/baseera-prayer/android/src/main/res/drawable-nodpi';
mkdirSync(dir, { recursive: true });
const p = JSON.parse(readFileSync('assets/b64/previews.json', 'utf8'));
for (const [k, v] of Object.entries(p)) writeFileSync(`${dir}/baseera_pv_${k}.webp`, Buffer.from(v, 'base64'));
console.log('Previews generated', Object.keys(p).join(','));

// Large notification icon: the Baseera logo on the app's dark green, square
{
  const sharp = (await import('sharp')).default;
  const logo = Buffer.from(readFileSync('assets/b64/logo.txt', 'utf8').trim(), 'base64');
  const inner = await sharp(logo).resize(150, 150, { fit: 'inside' }).png().toBuffer();
  await sharp({ create: { width: 192, height: 192, channels: 4, background: '#06201C' } }).composite([{ input: inner, gravity: 'center' }]).png().toFile(`${dir}/baseera_logo.png`);
  console.log('Logo large icon generated');
}
