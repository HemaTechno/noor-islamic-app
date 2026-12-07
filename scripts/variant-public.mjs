// Turns the source tree into the PUBLIC variant: no copyrighted adhan recordings, direct in-app updates.
import { readFileSync, writeFileSync, copyFileSync } from 'node:fs';
for (const n of [5, 6, 7]) copyFileSync('assets/sounds/adhan_4.mp3', `assets/sounds/adhan_${n}.mp3`);
let n = readFileSync('src/notifications.ts', 'utf8');
n = n.split('\n').filter((l) => !/id: 'adhan_[567]'/.test(l)).join('\n');
writeFileSync('src/notifications.ts', n);
let s = readFileSync('src/settings.ts', 'utf8');
s = s.replace(/adhan_[567]/g, 'adhan_1');
writeFileSync('src/settings.ts', s);
writeFileSync('src/variant.ts', 'export const FULL = false;\n');
console.log('public variant ready');
