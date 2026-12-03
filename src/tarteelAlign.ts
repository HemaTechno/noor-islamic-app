// Compares what the speech model heard with the real Quran text, word by word. Pure functions, no native code.

export type WordStatus = 'ok' | 'close' | 'wrong' | 'missing' | 'pending';
export type RefWord = { text: string; norm: string; ayah: number };
export type Aligned = { ref: RefWord; status: WordStatus; heard?: string };
export type AlignResult = { words: Aligned[]; extras: { before: number; heard: string; repeat?: boolean }[]; counts: Record<WordStatus, number>; heardCount: number };

/** Strip marks and unify spelling so the Uthmani text and the model's bare letters can be compared. */
export function norm(w: string): string {
  return w
    .replace(/[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\uFEFF\u200C\u200D\u0654\u0655]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/ء/g, '')
    .replace(/[^\u0621-\u064A]/g, '');
}

const BASMALA = ['بسم', 'الله', 'الرحمن', 'الرحيم'];
const lev = (a: string, b: string) => {
  const m = a.length, n = b.length;
  if (!m) return n;
  if (!n) return m;
  let prev = Array.from({ length: n + 1 }, (_, j) => j);
  for (let i = 1; i <= m; i++) {
    const cur = [i];
    for (let j = 1; j <= n; j++) cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    prev = cur;
  }
  return prev[n];
};

/** The words to recite for surah `n`, ayahs `from..to` (1-based). The basmala that the data glues to the first ayah is dropped. */
export function refWords(surah: { n: number; ayahs: string[] }, from: number, to: number): RefWord[] {
  const out: RefWord[] = [];
  for (let a = from; a <= to; a++) {
    let ws = (surah.ayahs[a - 1] || '').replace(/\uFEFF/g, '').split(/\s+/).filter(Boolean);
    if (a === 1 && surah.n !== 1 && surah.n !== 9 && ws.length >= 4 && BASMALA.every((b, i) => norm(ws[i]) === b)) ws = ws.slice(4);
    for (const w of ws) {
      const nw = norm(w);
      if (nw) out.push({ text: w, norm: nw, ayah: a });
    }
  }
  return out;
}

export function hearWords(text: string, ref: RefWord[], skipBasmala: boolean): string[] {
  let h = text.split(/\s+/).map(norm).filter(Boolean);
  if (skipBasmala && h.length >= 4 && BASMALA.every((b, i) => lev(h[i], b) <= 1) && !(ref.length >= 4 && BASMALA.every((b, i) => ref[i].norm === b))) h = h.slice(4);
  return h;
}

const subCost = (r: string, h: string) => {
  if (r === h) return 0;
  const d = lev(r, h);
  if (d === 1 && Math.max(r.length, h.length) >= 4) return 0.35;
  return 1.2;
};

/** `final` false = live, the reader may not be done, so the unread tail stays "pending". */
export function align(ref: RefWord[], heard: string[], live = false): AlignResult {
  // while recording, the last heard word may be cut off mid-word: accept it if it starts the reference word
  const sc = (r: string, h: string, j: number) => (live && j === heard.length - 1 && h.length >= 2 && r.startsWith(h) ? 0 : subCost(r, h));
  const n = ref.length, m = heard.length;
  const dp: number[][] = Array.from({ length: n + 1 }, () => new Array(m + 1).fill(0));
  const bt: number[][] = Array.from({ length: n + 1 }, () => new Array(m + 1).fill(0)); // 0 diag, 1 del (ref missing), 2 ins (extra heard)
  // the reader may start anywhere in the range (e.g. skip the basmala): leading unread words cost almost nothing
  for (let i = 1; i <= n; i++) { dp[i][0] = i * 0.05; bt[i][0] = 1; }
  for (let j = 1; j <= m; j++) { dp[0][j] = j; bt[0][j] = 2; }
  for (let i = 1; i <= n; i++) {
    for (let j = 1; j <= m; j++) {
      const d = dp[i - 1][j - 1] + sc(ref[i - 1].norm, heard[j - 1], j - 1);
      const del = dp[i - 1][j] + 1;
      const ins = dp[i][j - 1] + 1;
      if (d <= del && d <= ins) { dp[i][j] = d; bt[i][j] = 0; }
      else if (del <= ins) { dp[i][j] = del; bt[i][j] = 1; }
      else { dp[i][j] = ins; bt[i][j] = 2; }
    }
  }
  // the reader may stop early: the best end point is any reference prefix
  let bi = 0, best = Infinity;
  for (let i = 0; i <= n; i++) if (dp[i][m] < best - 1e-9) { best = dp[i][m]; bi = i; }
  if (m === 0) bi = 0;
  const words: Aligned[] = ref.map((r) => ({ ref: r, status: 'pending' as WordStatus }));
  const extras: { before: number; heard: string; repeat?: boolean }[] = [];
  let i = bi, j = m;
  while (i > 0 || j > 0) {
    const t = bt[i][j];
    if (i > 0 && j > 0 && t === 0) {
      const c = sc(ref[i - 1].norm, heard[j - 1], j - 1);
      words[i - 1] = { ref: ref[i - 1], status: c === 0 ? 'ok' : c < 1 ? 'close' : 'wrong', heard: heard[j - 1] };
      i--; j--;
    } else if (i > 0 && j === 0) { i--; } // leading words the reader skipped: stay 'pending'
    else if (i > 0 && t === 1) { words[i - 1] = { ref: ref[i - 1], status: 'missing' }; i--; }
    else { extras.push({ before: i, heard: heard[j - 1] }); j--; }
  }
  extras.reverse();
  // a run of extra words that are really words of the text again = the reader repeated a phrase, not a mistake
  const refSet = new Set(ref.map((r) => r.norm));
  for (let a = 0; a < extras.length; ) {
    let b = a;
    while (b < extras.length && extras[b].before === extras[a].before) b++;
    const run = extras.slice(a, b);
    if (run.filter((e) => refSet.has(e.heard)).length >= Math.ceil(run.length * 0.7)) run.forEach((e) => { e.repeat = true; });
    a = b;
  }
  const counts: Record<WordStatus, number> = { ok: 0, close: 0, wrong: 0, missing: 0, pending: 0 };
  words.forEach((w) => counts[w.status]++);
  return { words, extras, counts, heardCount: m };
}

/** Index of the first reference word that was read wrong or skipped (a skip only counts once later words were heard). */
export function firstProblem(r: AlignResult): number {
  for (let i = 0; i < r.words.length; i++) if (r.words[i].status === 'wrong' || r.words[i].status === 'missing') return i;
  return -1;
}
