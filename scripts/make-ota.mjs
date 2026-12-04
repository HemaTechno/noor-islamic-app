// Writes the expo-updates manifest for an `expo export` output directory, plus the list of files to upload.
// Usage: node scripts/make-ota.mjs <export-dir> <runtime-version> [scope-key] [release-base-url]
import { readdirSync, statSync, readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join, extname, basename } from 'node:path';

const dir = process.argv[2] || 'ota-out';
const runtimeVersion = process.argv[3] || 'dev1';
const scopeKey = process.argv[4] || 'https://raw.githubusercontent.com';
const base = (process.argv[5] || 'https://github.com/HemaTechno/baseera-config/releases/download/ota/').replace(/\/?$/, '/');

const files = [];
const walk = (d) => { for (const e of readdirSync(d)) { const p = join(d, e); if (statSync(p).isDirectory()) walk(p); else files.push(p); } };
walk(dir);

const TYPES = {
  '.hbc': 'application/javascript', '.js': 'application/javascript', '.ttf': 'font/ttf', '.otf': 'font/otf',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.webp': 'image/webp',
  '.svg': 'image/svg+xml', '.json': 'application/json', '.mp3': 'audio/mpeg', '.wav': 'audio/wav', '.txt': 'text/plain',
};
const contentType = (f) => TYPES[extname(f).toLowerCase()] || 'application/octet-stream';
// expo-updates compares an asset's expected hash with the base64url (no padding) SHA-256 of the downloaded file
const sha = (f) => createHash('sha256').update(readFileSync(f)).digest('base64url');

const bundle = files.find((f) => /[\\/]_expo[\\/]static[\\/]js[\\/]android[\\/].+\.(hbc|js)$/.test(f));
if (!bundle) { console.error('make-ota: no android bundle found under ' + dir); process.exit(1); }

// the id must be a UUID and must stay the same for the same bundle, so a phone does not re-download it forever
const digest = createHash('sha256').update(readFileSync(bundle)).digest('hex');
const id = `${digest.slice(0, 8)}-${digest.slice(8, 12)}-${digest.slice(12, 16)}-${digest.slice(16, 20)}-${digest.slice(20, 32)}`;

const assets = files.filter((f) => f !== bundle).map((f) => {
  const ext = extname(f);
  return {
    key: basename(f, ext),
    fileExtension: ext.replace(/^\./, ''),
    contentType: contentType(f),
    url: base + basename(f),
    hash: sha(f),
  };
});

const manifest = {
  id,
  createdAt: new Date().toISOString(),
  runtimeVersion,
  launchAsset: { key: 'bundle', contentType: 'application/javascript', url: base + basename(bundle), hash: sha(bundle) },
  assets,
  metadata: {},
  extra: { scopeKey },
};

writeFileSync('ota-manifest.json', JSON.stringify(manifest, null, 2) + '\n');
writeFileSync('ota-files.txt', files.join('\n') + '\n');
console.log(`make-ota: ${files.length} files, bundle ${basename(bundle)}, runtime ${runtimeVersion}, id ${id}`);
