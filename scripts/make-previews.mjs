// Decodes the rendered widget picker previews into real drawables (Huawei ignores previewLayout).
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
const dir = 'modules/baseera-prayer/android/src/main/res/drawable-nodpi';
mkdirSync(dir, { recursive: true });
const p = JSON.parse(readFileSync('assets/b64/previews.json', 'utf8'));
for (const [k, v] of Object.entries(p)) writeFileSync(`${dir}/baseera_pv_${k}.webp`, Buffer.from(v, 'base64'));
console.log('Previews generated', Object.keys(p).join(','));
