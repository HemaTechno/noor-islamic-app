export type Theme = {
  id: string; name: string; light?: boolean;
  bgTop: string; bgMid: string; bgBottom: string;
  glass: string; glassStrong: string; glassBorder: string; glassEdge: string; card: string;
  primary: string; gold: string; text: string; muted: string;
  orb1: string; orb2: string; orb3: string; tabBg: string; surface?: string;
};

const dark = (o: Partial<Theme> & Pick<Theme, 'id' | 'name' | 'bgTop' | 'bgMid' | 'bgBottom' | 'primary' | 'gold' | 'orb1' | 'orb2' | 'orb3' | 'tabBg'>): Theme => ({
  glass: 'rgba(255,255,255,0.09)', glassStrong: 'rgba(255,255,255,0.16)', glassBorder: 'rgba(255,255,255,0.22)', glassEdge: 'rgba(255,255,255,0.4)', card: 'rgba(12,16,18,0.72)',
  text: '#F7F5EC', muted: 'rgba(247,245,236,0.62)', ...o,
});

export const THEMES: Theme[] = [
  dark({ id: 'nest', name: 'الليل', bgTop: '#0A0D11', bgMid: '#0C1216', bgBottom: '#080B0E', primary: '#3FA98C', gold: '#D9B36A', glass: 'rgba(255,255,255,0.055)', glassStrong: 'rgba(255,255,255,0.10)', glassBorder: 'rgba(255,255,255,0.14)', glassEdge: 'rgba(255,255,255,0.26)', text: '#F4F2EA', muted: '#9AA3A0', orb1: 'rgba(63,169,140,0.20)', orb2: 'rgba(217,179,106,0.12)', orb3: 'rgba(70,100,140,0.12)', tabBg: 'rgba(14,19,22,0.94)' }),
  dark({ id: 'emerald', name: 'زمردي', bgTop: '#06201C', bgMid: '#0B2B3A', bgBottom: '#0A1530', primary: '#2FBF9B', gold: '#F0CF6B', orb1: 'rgba(47,191,155,0.35)', orb2: 'rgba(240,207,107,0.16)', orb3: 'rgba(90,110,255,0.18)', tabBg: 'rgba(11,43,58,0.92)' }),
  dark({ id: 'night', name: 'ليل أزرق', bgTop: '#0A0F24', bgMid: '#111A3C', bgBottom: '#1A1245', primary: '#8B7BFF', gold: '#FFD479', orb1: 'rgba(139,123,255,0.35)', orb2: 'rgba(255,212,121,0.14)', orb3: 'rgba(60,140,255,0.2)', tabBg: 'rgba(17,26,60,0.94)' }),
  dark({ id: 'royal', name: 'بنفسجي', bgTop: '#1A0B2E', bgMid: '#2A1250', bgBottom: '#120A2A', primary: '#B07CFF', gold: '#F5D77A', orb1: 'rgba(176,124,255,0.38)', orb2: 'rgba(245,215,122,0.14)', orb3: 'rgba(255,100,180,0.16)', tabBg: 'rgba(42,18,80,0.94)' }),
  dark({ id: 'gold', name: 'ذهبي', bgTop: '#1B1405', bgMid: '#2A1E08', bgBottom: '#120D04', primary: '#E8B53A', gold: '#FFE08A', orb1: 'rgba(232,181,58,0.3)', orb2: 'rgba(255,140,60,0.14)', orb3: 'rgba(255,224,138,0.1)', tabBg: 'rgba(42,30,8,0.94)' }),
  dark({ id: 'rose', name: 'وردي', bgTop: '#2A0A16', bgMid: '#3A1022', bgBottom: '#1A0710', primary: '#FF7A9C', gold: '#FFD6A0', orb1: 'rgba(255,122,156,0.32)', orb2: 'rgba(255,214,160,0.12)', orb3: 'rgba(200,80,255,0.14)', tabBg: 'rgba(58,16,34,0.94)' }),
  dark({ id: 'amoled', name: 'أسود', bgTop: '#000000', bgMid: '#050505', bgBottom: '#000000', primary: '#3DDC97', gold: '#F0CF6B', glass: 'rgba(255,255,255,0.07)', orb1: 'rgba(61,220,151,0.12)', orb2: 'rgba(240,207,107,0.06)', orb3: 'rgba(90,110,255,0.08)', tabBg: 'rgba(12,12,12,0.96)' }),
  {
    id: 'light', name: 'فاتح', light: true,
    bgTop: '#F4F1E8', bgMid: '#EAF3EF', bgBottom: '#E3ECF5',
    glass: 'rgba(255,255,255,0.7)', glassStrong: 'rgba(255,255,255,0.9)', glassBorder: 'rgba(0,0,0,0.08)', glassEdge: 'rgba(255,255,255,1)', card: 'rgba(255,255,255,0.82)',
    primary: '#17936F', gold: '#9A6B00', text: '#14231F', muted: 'rgba(20,35,31,0.6)',
    orb1: 'rgba(47,191,155,0.25)', orb2: 'rgba(240,207,107,0.3)', orb3: 'rgba(90,110,255,0.12)', tabBg: 'rgba(255,255,255,0.95)',
  },
];

// Mutable on purpose: App remounts its tree with a new key when the theme changes.
export const colors: Theme = { ...THEMES[0] };
const rgb = (hex: string) => { const h = hex.replace('#', ''); return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)]; };
const rgba = (hex: string, a: number) => { const [r, g, b] = rgb(hex); return `rgba(${r},${g},${b},${a})`; };
/** One design system: spacing / radius tokens shared by every screen. */
export const ds = { radius: 24, radiusSm: 16, radiusPill: 28, pad: 16, gap: 12, bar: 60 };
export function applyTheme(id: string) {
  const t = THEMES.find((x) => x.id === id) || THEMES[0];
  Object.assign(colors, t);
  // Every surface (cards, both bars, sheets) is tinted from the theme's own background so they always match.
  colors.surface = t.light ? '#FFFFFF' : t.bgMid;
  if (!t.light) { colors.card = rgba(t.bgMid, 0.78); colors.tabBg = rgba(t.bgMid, 0.97); }
  else { colors.card = 'rgba(255,255,255,0.82)'; colors.tabBg = 'rgba(255,255,255,0.92)'; }
}

let version = 0;
const base = applyTheme;
export function applyThemeLive(id: string) { base(id); version++; }

/** StyleSheet that re-evaluates after a theme switch (styles reference the mutable `colors`). */
export function lazyStyles<T extends object>(factory: () => T): T {
  let cached: T | null = null;
  let v = -1;
  return new Proxy({} as T, {
    get(_t, k) {
      if (!cached || v !== version) { cached = factory(); v = version; }
      return (cached as any)[k];
    },
  });
}
