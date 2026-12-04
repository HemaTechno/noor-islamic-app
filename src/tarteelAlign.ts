// Compares what the speech model heard with the real Quran text, word by word. Pure functions, no native code.

export type WordStatus = 'ok' | 'close' | 'wrong' | 'missing' | 'pending';
export type RefWord = { text: string; norm: string; ayah: number };
export type Aligned = { ref: RefWord; status: WordStatus; heard?: string };
export type AlignResult = { words: Aligned[]; extras: { before: number; heard: string; repeat?: boolean }[]; counts: Record<WordStatus, number>; heardCount: number; reached: number };

/** Strip marks and unify spelling so the Uthmani text and the model's bare letters can be compared. */
export function norm(w: string): string {
  return w
    // the dagger alif (U+0670) is dropped: the speech model writes the Uthmani rasm, which has no letter for it, so a
    // correctly recited مالك comes out as ملك and الصراط as الصرط. Comparing against the same spelling the model uses keeps
    // the match exact on letters. Whether the long vowel was held is not something this model can hear, and the result says so.
    .replace(/\u0670/g, '')
    .replace(/[\u064B-\u065F\u06D6-\u06ED\u0640\uFEFF\u200C\u200D\u0654\u0655]/g, '')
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

// Comparison key. Only genuine spelling equivalences, never a letter the reader could have dropped:
// صراط/سراط is a real qira'at variant, and the long silah on a pronoun ه is the same word.
// An alif is NEVER removed: dropping it changes the word (مالك is not ملك, صراط is not صرط).
// صراط/سراط is a real qira'at variant. The second list is the handful of words where the dagger alif is a reading aid,
// not a written long vowel: the recogniser writes them without the alif and they are still the same word.
// مالك, صراط and العالمين are NOT in it: there the alif is pronounced, and dropping it is a mistake.
const QIRAAT: Record<string, string> = { سراط: 'صراط' };
const NO_ALIF: Record<string, string> = {
  الرحمان: 'الرحمن', هاذا: 'هذا', هاذه: 'هذه', هاذان: 'هذان', هاذين: 'هذين',
  ذالك: 'ذلك', ذالكم: 'ذلكم', اولائك: 'اولئك', لاكن: 'لكن', الاله: 'الاله',
};
const key = (w: string) => (NO_ALIF[QIRAAT[w] || w] || QIRAAT[w] || w).replace(/^(.{2,}[مه])و$/, '$1');
// Cost of saying heard word h where the text has r.
// 0    = the same word, it is the only thing that can ever be marked right
// 1.5  = one letter off: shown as قريبة, never counted in the score
// 2.5  = a different word: the DP must not glue it to this one, it stays an extra and the text word stays unmarked
const subCost = (r: string, h: string) => {
  if (r === h) return 0;
  if (r.length >= 3 && h.length >= 3 && key(r) === key(h)) return 0;
  const d = lev(r, h);
  const mx = Math.max(r.length, h.length);
  if (mx <= 3) return 2.5;
  if (d === 1) return 1.5;
  return 2.5;
};

/** `live` = the reader may not be done, so the unread tail stays "pending". */
export function align(ref: RefWord[], heard: string[], live = false): AlignResult {
  // while recording, the last heard word may still be growing or be half a word: hold it back until the next word (or the stop) confirms it.
  // Accuracy over speed: the highlight lags the voice by a word and never runs ahead of it.
  if (live && heard.length > 0) {
    const last = heard[heard.length - 1];
    const exact = last.length >= 3 && ref.some((r) => r.norm === last);
    if (!exact) heard = heard.slice(0, -1);
  }
  const a = alignPass(ref, heard, LEAD_CHEAP);
  // when the model drops a run of words (a whole ayah, or a phrase said twice) matching can cost more than calling the whole
  // take "words said before the range", which scores 0 of 0 and throws away every correct word. Retry once with leading words
  // priced like a skipped reference word, and keep the retry only when it actually matches something.
  if (heard.length > 0 && a.reached === 0) {
    const b = alignPass(ref, heard, LEAD_FULL);
    if (b.reached > 0) return b;
  }
  return a;
}

const LEAD_CHEAP = 0.3;
const LEAD_FULL = 1;

function alignPass(ref: RefWord[], heard: string[], leadCost: number): AlignResult {
  const sc = (r: string, h: string, _j: number) => subCost(r, h);
  const n = ref.length, m = heard.length;
  const dp: number[][] = Array.from({ length: n + 1 }, () => new Array(m + 1).fill(0));
  const bt: number[][] = Array.from({ length: n + 1 }, () => new Array(m + 1).fill(0)); // 0 diag, 1 del (ref missing), 2 ins (extra heard), 3 two heard pieces = one ref word
  const MERGE = 0.05;
  const c3 = (i: number, j: number) => { const c = subCost(ref[i - 1].norm, heard[j - 2] + heard[j - 1]); return c === 0 ? c + MERGE : Infinity; };
  // the reader may start anywhere in the range (e.g. skip the basmala): leading unread words cost almost nothing
  for (let i = 1; i <= n; i++) { dp[i][0] = i * 0.05; bt[i][0] = 1; }
  // words heard before the chosen range (the reader started earlier) are cheap extras, so they cannot drag the real alignment off
  for (let j = 1; j <= m; j++) { dp[0][j] = j * leadCost; bt[0][j] = 2; }
  for (let i = 1; i <= n; i++) {
    for (let j = 1; j <= m; j++) {
      const d = dp[i - 1][j - 1] + sc(ref[i - 1].norm, heard[j - 1], j - 1);
      const del = dp[i - 1][j] + 1;
      const ins = dp[i][j - 1] + 1;
      let bestV = d, bestT = 0;
      if (del < bestV) { bestV = del; bestT = 1; }
      if (ins < bestV) { bestV = ins; bestT = 2; }
      if (j >= 2) { const v = dp[i - 1][j - 2] + c3(i, j); if (v < bestV - 1e-9) { bestV = v; bestT = 3; } }
      dp[i][j] = bestV; bt[i][j] = bestT;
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
    if (i > 0 && j > 1 && t === 3) {
      const c = c3(i, j) - MERGE;
      words[i - 1] = { ref: ref[i - 1], status: c === 0 ? 'ok' : 'close', heard: heard[j - 2] + heard[j - 1] };
      i--; j -= 2;
    } else if (i > 0 && j > 0 && t === 0) {
      const c = sc(ref[i - 1].norm, heard[j - 1], j - 1);
      words[i - 1] = { ref: ref[i - 1], status: c === 0 ? 'ok' : 'close', heard: heard[j - 1] };
      i--; j--;
    } else if (i > 0 && j === 0) { i--; } // leading words the reader skipped: stay 'pending'
    // a word with no heard word behind it is NOT marked: no evidence means unmarked, never a red word he may not have said
    else if (i > 0 && t === 1) { i--; }
    else { extras.push({ before: i, heard: heard[j - 1] }); j--; }
  }
  extras.reverse();
  // a run of extra words that are really words of the text again = the reader repeated a phrase, not a mistake
  const refSet = new Set(ref.map((r) => r.norm));
  for (let a = 0; a < extras.length; ) {
    let b = a;
    while (b < extras.length && extras[b].before === extras[a].before) b++;
    const run = extras.slice(a, b);
    // pieces of a text word (a split fragment) count as part of the repeat too
    const inText = (h: string) => refSet.has(h) || ref.some((r) => (h.length >= 4 && lev(r.norm, h) <= 1) || (h.length >= 2 && r.norm.includes(h)));
    if (run.filter((e) => inText(e.heard)).length >= Math.ceil(run.length * 0.7)) run.forEach((e) => { e.repeat = true; });
    a = b;
  }
  const counts: Record<WordStatus, number> = { ok: 0, close: 0, wrong: 0, missing: 0, pending: 0 };
  words.forEach((w) => counts[w.status]++);
  const reached = counts.ok + counts.close + counts.wrong;
  return { words, extras, counts, heardCount: m, reached };
}

/** Index of the first reference word that was read wrong (a mark always needs a heard word behind it). */
export function firstProblem(r: AlignResult): number {
  for (let i = 0; i < r.words.length; i++) if (r.words[i].status === 'wrong') return i;
  return -1;
}

// ---------- true score, per ayah ----------

export type Score = { right: number; close: number; wrong: number; unverified: number; checked: number; span: number; pct: number };

/** The score a mark can stand behind. The denominator is every word of the range he actually attempted, from the first word
 *  we could place to the last, so a word we could not hear pulls the score down instead of disappearing from the total.
 *  Only an exact match is right. A near match is its own number. */
export function scoreOf(r: AlignResult): Score {
  let start = -1, end = -1;
  r.words.forEach((w, i) => { if (w.status !== 'pending') { if (start < 0) start = i; end = i; } });
  const span = start < 0 ? 0 : end - start + 1;
  const slice = start < 0 ? [] : r.words.slice(start, end + 1);
  const right = slice.filter((w) => w.status === 'ok').length;
  const close = slice.filter((w) => w.status === 'close').length;
  const wrong = slice.filter((w) => w.status === 'wrong').length;
  const unverified = slice.filter((w) => w.status === 'pending').length;
  return { right, close, wrong, unverified, checked: right + close + wrong, span, pct: span ? Math.round((right / span) * 100) : 0 };
}

export type AyahStatus = 'mutqan' | 'review' | 'unread';
export type AyahRow = { ayah: number; total: number; right: number; close: number; wrong: number; unverified: number; status: AyahStatus };

/** One row per ayah in the range. متقنة needs every word of the ayah heard and right; an ayah with no audio at all is unread, not wrong. */
export function byAyah(r: AlignResult): AyahRow[] {
  const m = new Map<number, AyahRow>();
  for (const w of r.words) {
    const a = w.ref.ayah;
    let row = m.get(a);
    if (!row) { row = { ayah: a, total: 0, right: 0, close: 0, wrong: 0, unverified: 0, status: 'unread' }; m.set(a, row); }
    row.total++;
    if (w.status === 'ok') row.right++;
    else if (w.status === 'close') row.close++;
    else if (w.status === 'wrong') row.wrong++;
    else row.unverified++;
  }
  const out = Array.from(m.values());
  for (const row of out) {
    const touched = row.right + row.close + row.wrong;
    row.status = touched === 0 ? 'unread' : row.right === row.total ? 'mutqan' : 'review';
  }
  return out;
}

export type Confidence = { mapped: number; heard: number; level: 'high' | 'medium' | 'low' };

/** How much of what was heard could be tied to the expected text. Low confidence means the take should not be scored at all. */
export function confidence(r: AlignResult): Confidence {
  const heard = r.heardCount;
  const mapped = r.counts.ok + r.counts.close + r.counts.wrong;
  const ratio = heard ? mapped / heard : 0;
  return { mapped, heard, level: heard < 3 ? 'low' : ratio >= 0.6 ? 'high' : ratio >= 0.35 ? 'medium' : 'low' };
}
