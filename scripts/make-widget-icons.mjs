// Rasterises the small vector icons into density-specific PNGs.
//
// Why: home-screen widgets are inflated by the launcher (RemoteViews), not by our
// app. Several OEM launchers, Huawei/EMUI among them, fail to inflate a widget
// layout that pulls a VectorDrawable and show "Problem loading widget" instead.
// Keeping a PNG in the density buckets makes the platform resolve a bitmap for
// every density a phone actually uses, with no code change anywhere.
import sharp from 'sharp';
import { readFileSync, writeFileSync, mkdirSync, readdirSync, existsSync } from 'node:fs';
import path from 'node:path';

const RES = 'modules/baseera-prayer/android/src/main/res';
const DRAW = path.join(RES, 'drawable');
const DENSITIES = [['hdpi', 1.5], ['xhdpi', 2], ['xxhdpi', 3], ['xxxhdpi', 4]];

const num = (s, d = 0) => {
  const m = /(-?[0-9.]+)/.exec(s || '');
  return m ? parseFloat(m[1]) : d;
};

// #AARRGGBB or #RRGGBB -> {c:'#RRGGBB', o:alpha}, or null when fully transparent
const col = (v) => {
  if (!v) return null;
  const h = String(v).replace('#', '').trim();
  if (h.length === 8) {
    const a = parseInt(h.slice(0, 2), 16) / 255;
    if (!a) return null;
    return { c: '#' + h.slice(2), o: a };
  }
  if (h.length === 6) return { c: '#' + h, o: 1 };
  return null;
};

function toSvg(xml) {
  const vw = num(/android:viewportWidth="([^"]+)"/.exec(xml)?.[1], 24);
  const vh = num(/android:viewportHeight="([^"]+)"/.exec(xml)?.[1], 24);
  const w = num(/android:width="([^"]+)"/.exec(xml)?.[1], 24);
  const h = num(/android:height="([^"]+)"/.exec(xml)?.[1], 24);
  let body = '';
  for (const m of xml.matchAll(/<path\b([^>]*?)\/?>/g)) {
    const p = m[1];
    const d = /android:pathData="([^"]*)"/.exec(p)?.[1];
    if (!d) continue;
    const fill = col(/android:fillColor="([^"]*)"/.exec(p)?.[1]);
    const stroke = col(/android:strokeColor="([^"]*)"/.exec(p)?.[1]);
    const sw = num(/android:strokeWidth="([^"]*)"/.exec(p)?.[1], 0);
    const cap = /android:strokeLineCap="([^"]*)"/.exec(p)?.[1] || 'butt';
    const join = /android:strokeLineJoin="([^"]*)"/.exec(p)?.[1] || 'miter';
    const evenOdd = /android:fillType="evenOdd"/.test(p);
    const a = [`d="${d}"`];
    if (fill) {
      a.push(`fill="${fill.c}"`, `fill-opacity="${fill.o}"`);
      if (evenOdd) a.push('fill-rule="evenodd"');
    } else a.push('fill="none"');
    if (stroke && sw > 0) {
      a.push(`stroke="${stroke.c}"`, `stroke-opacity="${stroke.o}"`, `stroke-width="${sw}"`);
      a.push(`stroke-linecap="${cap}"`, `stroke-linejoin="${join}"`);
    }
    body += `<path ${a.join(' ')}/>`;
  }
  return {
    svg: `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${vw} ${vh}">${body}</svg>`,
    w,
    h,
  };
}

const files = readdirSync(DRAW).filter((f) => f.endsWith('.xml'));
let made = 0;
for (const f of files) {
  const src = readFileSync(path.join(DRAW, f), 'utf8');
  if (!/<vector\b/.test(src)) continue;
  const name = f.replace(/\.xml$/, '');
  const { svg, w, h } = toSvg(src);
  const buf = Buffer.from(svg);
  for (const [density, scale] of DENSITIES) {
    const dir = path.join(RES, `drawable-${density}`);
    if (!existsSync(dir)) mkdirSync(dir, { recursive: true });
    const px = Math.max(1, Math.round(w * scale));
    const out = path.join(dir, `${name}.png`);
    await sharp(buf, { density: 72 * scale })
      .resize({ width: px })
      .png()
      .toFile(out);
    made++;
  }
}
console.log(`Widget icons rasterised: ${made} files`);
