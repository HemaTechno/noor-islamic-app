import * as Location from 'expo-location';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Coords } from './location';
import { nativeSchedule } from './native';
import { computeDay, hijriText, PRAYER_NAMES, streakStats } from './prayer';
import { DHIKR_CLIPS, loadSettings, PRAYER_KEYS, Settings } from './settings';

export { PRAYER_NAMES };

export const DEFAULT_ADHAN = 'adhan_9';
export type SoundOption = { id: string; label: string; file: string | null };
// ids match the files bundled by the expo-notifications plugin (res/raw)
export const SOUNDS: SoundOption[] = [
  { id: 'adhan_8', label: 'الشيخ عبدالباسط', file: 'adhan_8.mp3' },
  { id: 'adhan_9', label: 'الشيخ ياسر الدوسري', file: 'adhan_9.mp3' },
  { id: 'adhan_10', label: 'الشيخ ناصر القطامي', file: 'adhan_10.mp3' },
  { id: 'default', label: 'نغمة الجهاز', file: null },
  { id: 'none', label: 'صامت', file: null },
];

const CITY_KEY = 'city-name';
const COORD_KEY = 'last-coords';
let lastCoords: Coords | null = null;
export const setLastCoords = (c: Coords) => { lastCoords = c; };

const SALAWAT = [
  'اللهم صلِّ وسلِّم على نبينا محمد ﷺ',
  'صلّوا على النبي ﷺ',
  'اللهم صلِّ على محمد وعلى آل محمد',
  'إن الله وملائكته يصلون على النبي، يا أيها الذين آمنوا صلوا عليه وسلموا تسليماً',
  'من صلى عليّ صلاة صلى الله عليه بها عشراً ﷺ',
];
const ISTIGHFAR = ['أستغفر الله العظيم وأتوب إليه', 'سبحان الله وبحمده، سبحان الله العظيم', 'لا إله إلا الله وحده لا شريك له', 'لا حول ولا قوة إلا بالله'];

const hasLatin = (x: string) => /[A-Za-z]/.test(x);
const hasArabic = (x: string) => /[\u0600-\u06FF]/.test(x);

const GOV: [string, number, number][] = [['القاهرة',30.04,31.24],['الجيزة',30.01,31.21],['الإسكندرية',31.2,29.92],['الغربية',30.79,31.0],['الدقهلية',31.04,31.38],['الشرقية',30.59,31.5],['المنوفية',30.56,31.0],['القليوبية',30.18,31.2],['البحيرة',31.04,30.47],['كفر الشيخ',31.11,30.94],['دمياط',31.42,31.81],['بورسعيد',31.26,32.3],['الإسماعيلية',30.6,32.27],['السويس',29.97,32.55],['الفيوم',29.31,30.84],['بني سويف',29.07,31.1],['المنيا',28.11,30.75],['أسيوط',27.18,31.18],['سوهاج',26.56,31.69],['قنا',26.16,32.72],['الأقصر',25.69,32.64],['أسوان',24.09,32.9],['مطروح',31.35,27.24],['شمال سيناء',31.13,33.8],['جنوب سيناء',28.24,33.62],['البحر الأحمر',27.26,33.81],['الوادي الجديد',25.44,30.55]];
function govName(c: Coords): string {
  let best = '', bd = 1e9;
  for (const [n, la, lo] of GOV) { const d = Math.hypot(la - c.latitude, (lo - c.longitude) * Math.cos((c.latitude * Math.PI) / 180)); if (d < bd) { bd = d; best = n; } }
  return bd < 1.2 ? best : '';
}

/** City name in the language the user picked (Arabic by default). Cached per language so it also works offline. */
async function resolveCity(c: Coords, lang: 'ar' | 'en' = 'ar'): Promise<string> {
  const key = `${CITY_KEY}-${lang}`;
  const cached = (await AsyncStorage.getItem(key)) || '';
  try {
    const ctl = new AbortController();
    const tm = setTimeout(() => ctl.abort(), 4000);
    const res = await fetch(`https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&accept-language=${lang}&lat=${c.latitude}&lon=${c.longitude}`, { signal: ctl.signal, headers: { 'Accept-Language': lang } });
    clearTimeout(tm);
    const j: any = await res.json();
    const a = j?.address || {};
    const name: string = a.city || a.town || a.village || a.county || a.state || '';
    if (name && (lang === 'ar' ? hasArabic(name) : !hasArabic(name))) { await AsyncStorage.setItem(key, name); return name; }
  } catch {}
  if (cached) return cached;
  if (lang === 'ar') return govName(c);
  if (lang === 'en') {
    try {
      const r = await Location.reverseGeocodeAsync(c);
      const x = r[0];
      const name = x?.city || x?.subregion || x?.region || '';
      if (name && hasLatin(name)) { await AsyncStorage.setItem(key, name); return name; }
    } catch {}
  }
  return '';
}

const pad = (n: number) => String(n).padStart(2, '0');
const doneKey = (d: Date) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
const at = (d: Date, h: number, m: number) => { const x = new Date(d); x.setHours(h, m, 0, 0); return x; };

function resolveSound(id: string, s: Settings): string {
  if (id === 'default' || id === 'none') return id;
  if (id.startsWith('custom_')) { const c = (s.customSounds || []).find((x) => x.id === id); return c ? 'uri:' + c.uri : DEFAULT_ADHAN; }
  return SOUNDS.some((o) => o.id === id) ? id : DEFAULT_ADHAN;
}

type Ev = { t: number; title: string; body: string; sound: string; iqama?: number; iqamaSnd?: boolean };

function buildEvents(c: Coords, s: Settings, fardDone: number, doneMap: Record<string, boolean>) {
  const entries: any[] = [];
  const events: Ev[] = [];
  const now = Date.now();
  // route: which screen the notification opens when it is tapped (Prayer / Quran / Azkar / Reminders)
  const push = (t: Date, title: string, body: string, sound: string, iqama?: number, route?: string) => {
    if (!(t.getTime() > now || (iqama && t.getTime() + iqama * 60000 > now))) return;
    const base: any = { t: t.getTime(), title, body, sound };
    if (route) base.route = route;
    if (iqama) { base.iqama = iqama; if (s.iqamaSound) base.iqamaSnd = true; }
    events.push(base);
  };
  for (let d = 0; d < 14; d++) {
    const day = new Date();
    day.setDate(day.getDate() + d);
    const t = computeDay(c, day, s);
    const dayKey = `${day.getFullYear()}-${pad(day.getMonth() + 1)}-${pad(day.getDate())}`;
    const h = hijriText(day);
    for (const k of PRAYER_KEYS) {
      entries.push({ k, n: PRAYER_NAMES[k], t: t[k].getTime(), day: dayKey, dk: doneKey(day), hijri: h });
      if (s.alertsOn && s.alert[k]) {
        push(t[k], k === 'sunrise' ? 'حان وقت الشروق' : `حان الآن موعد صلاة ${PRAYER_NAMES[k]}`, k === 'sunrise' ? 'انتهى وقت الفجر' : 'حيّ على الصلاة', resolveSound(s.sound[k], s), k !== 'sunrise' && s.iqamaOn !== false ? (s.iqamaMins?.[k as 'fajr'] ?? 0) : 0, 'Prayer');
      }
      if (s.alertsOn && k !== 'sunrise') {
        if (s.preMin > 0) push(new Date(t[k].getTime() - s.preMin * 60000), `بقي ${s.preMin} دقيقة على صلاة ${PRAYER_NAMES[k]}`, 'استعدّ للصلاة', 'default', 0, 'Prayer');
      }
    }
    // streak reminder: 23:30, only while today's five fards are not all confirmed
    if (s.alertsOn && (d > 0 || fardDone < 5)) {
      push(at(day, 23, 30), 'سلسلتك هتضيع', 'فاضل نص ساعة على منتصف الليل ولسه ما سجلتش الخمس صلوات النهاردة. علّم على اللي صليتها عشان سلسلتك تكمل.', 'none', 0, 'Prayer');
    }
    // reminders
    const r = s.reminders;
    const dow = day.getDay();
    if (r.morning.on) push(at(day, r.morning.hour, r.morning.minute), 'أذكار الصباح', 'أصبحنا وأصبح الملك لله. افتح التطبيق لقراءة أذكار الصباح', 'default', 0, 'Azkar');
    if (r.evening.on) push(at(day, r.evening.hour, r.evening.minute), 'أذكار المساء', 'أمسينا وأمسى الملك لله. افتح التطبيق لقراءة أذكار المساء', 'default', 0, 'Azkar');
    if (r.sleep.on) push(at(day, r.sleep.hour, r.sleep.minute), 'أذكار النوم', 'لا تنسَ أذكار النوم قبل أن تنام', 'default', 0, 'Azkar');
    if (r.kahf.on && dow === 5) push(at(day, r.kahf.hour, r.kahf.minute), 'يوم الجمعة', 'لا تنسَ قراءة سورة الكهف والإكثار من الصلاة على النبي ﷺ', 'default', 0, 'Quran');
    if (r.khatma.on) push(at(day, r.khatma.hour, r.khatma.minute), 'وردك من القرآن', 'حان وقت وردك اليومي من القرآن الكريم', 'default', 0, 'Quran');
    if (r.wird && r.wird.on) push(at(day, r.wird.hour, r.wird.minute), 'ورد البصيرة', 'حان وقت وردك النهاردة. افتح التطبيق واقرأ وردك، ولو في مجموعة شوف ورد أصحابك.', 'default', 0, 'Tools');
    if (r.sunnahFast.on && (dow === 0 || dow === 3)) push(at(day, 20, 0), 'صيام سنّة', dow === 0 ? 'غداً الاثنين، يُستحب صيامه' : 'غداً الخميس، يُستحب صيامه', 'default', 0, 'Reminders');
    if (d < 4 && r.salawat.on) {
      let i = 0;
      for (let m = r.salawat.from * 60; m <= r.salawat.to * 60; m += Math.max(5, r.salawat.everyMin)) {
        push(at(day, Math.floor(m / 60), m % 60), 'الصلاة على النبي ﷺ', SALAWAT[(d * 7 + i++) % SALAWAT.length], 'default', 0, 'Azkar');
      }
    }
    if (d < 3 && r.istighfar.on) {
      let i = 0;
      for (let m = 7 * 60; m <= 23 * 60; m += Math.max(15, r.istighfar.everyMin)) {
        push(at(day, Math.floor(m / 60), m % 60), 'ذكر', ISTIGHFAR[(d + i++) % ISTIGHFAR.length], 'default', 0, 'Azkar');
      }
    }
  }
  // repeat a reminder every 5 minutes after a fard until it is confirmed or the next prayer starts
  if (s.alertsOn && s.nudge !== false) {
    const fard = entries.filter((e) => e.k !== 'sunrise').sort((a, b) => a.t - b.t);
    const nowD = new Date();
    const todayKey = `${nowD.getFullYear()}-${pad(nowD.getMonth() + 1)}-${pad(nowD.getDate())}`;
    const tmr = new Date(nowD.getTime() + 86400000);
    const tomorrowKey = `${tmr.getFullYear()}-${pad(tmr.getMonth() + 1)}-${pad(tmr.getDate())}`;
    for (let i = 0; i < fard.length; i++) {
      const cur = fard[i];
      if (cur.day !== todayKey && cur.day !== tomorrowKey) continue;
      const nextT = i + 1 < fard.length ? fard[i + 1].t : cur.t + 6 * 3600 * 1000;
      if (doneMap[`${cur.dk}-${cur.k}`]) continue;
      for (let m = 15; m <= 60; m += 15) {
        const when = cur.t + m * 60000;
        if (when >= nextT) break;
        push(new Date(when), `هل صلّيت ${PRAYER_NAMES[cur.k]}؟`, 'لسه ما سجّلتهاش. افتح التطبيق وعلّم عليها عشان سلسلتك تكمل.', 'default', 0, 'Prayer');
      }
    }
  }
  events.sort((a, b) => a.t - b.t);
  // the native layer holds 900 events: never let reminders crowd out adhan/pre-prayer alerts for later days
  const isPrayer = (e: Ev) => e.title.startsWith('حان') || e.title.startsWith('بقي');
  const prayerEv = events.filter(isPrayer);
  const otherEv = events.filter((e) => !isPrayer(e)).slice(0, Math.max(0, 900 - prayerEv.length));
  return { entries, events: [...prayerEv, ...otherEv].sort((a, b) => a.t - b.t) };
}

/** Computes everything offline and hands it to the native alarm/notification/widget layer. */
export async function schedulePrayerAlerts(coords: Coords): Promise<boolean> {
  try {
    lastCoords = coords;
    const s = await loadSettings();
    // Asking for notifications belongs to the permission gate and nowhere else: this used to fire a
    // request from the scheduling path, on first launch, before the gate had even drawn, and then
    // record a flag that stopped it ever asking again. The gate reads the real state instead.
    const lang = (s.cityLang === 'en' ? 'en' : 'ar') as 'ar' | 'en';
    const city = await Promise.race([resolveCity(coords, lang), new Promise<string>((r) => setTimeout(async () => r((await AsyncStorage.getItem(`${CITY_KEY}-${lang}`)) || ''), 5000))]);
    let doneMap: Record<string, boolean> = {};
    try { const rawDone = await AsyncStorage.getItem('prayer-done'); doneMap = rawDone ? JSON.parse(rawDone) : {}; } catch {}
    const nowD = new Date();
    const dk = doneKey(nowD);
    const fardDone = PRAYER_KEYS.filter((k) => k !== 'sunrise' && doneMap[`${dk}-${k}`]).length;
    const { entries, events } = buildEvents(coords, s, fardDone, doneMap);
    let streak: any = { cur: 0, best: 0, done: 0, day: '' };
    try {
      const raw = await AsyncStorage.getItem('prayer-done');
      const st = streakStats(raw ? JSON.parse(raw) : {});
      const nd = new Date();
      streak = { cur: st.cur, best: st.best, done: st.doneToday, day: `${nd.getFullYear()}-${nd.getMonth() + 1}-${nd.getDate()}` };
    } catch {}
    const dhikr = (s.dhikrAudio || []).filter((it) => it.on && DHIKR_CLIPS.some((c) => c.id === it.id)).map((it) => { const c = DHIKR_CLIPS.find((x) => x.id === it.id)!; return { clip: c.clip, text: c.text, everyMin: it.everyMin, loud: it.loud }; });
    nativeSchedule(JSON.stringify({ enabled: s.alertsOn, city, lat: coords.latitude, lon: coords.longitude, statusNotif: s.statusNotif, dndBypass: s.dndBypass !== false, lock: !!s.lock, lockMin: s.lockMin ?? 10, lockSnooze: s.lockSnooze ?? 2, widget: s.widget, streak, entries, events, dhikr }));
    return true;
  } catch {
    return false;
  }
}

/** Re-run with the last known place (after a setting changed). */
export async function reschedule() {
  let c = lastCoords;
  if (!c) {
    try { const raw = await AsyncStorage.getItem(COORD_KEY); if (raw) c = JSON.parse(raw); } catch {}
  }
  return schedulePrayerAlerts(c || { latitude: 30.0444, longitude: 31.2357 });
    }
