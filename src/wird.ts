import AsyncStorage from '@react-native-async-storage/async-storage';

// الورد اليومي: the personal ward lives entirely on the phone. A group is an
// invite code plus a member token; the server only holds who read on which day,
// so the app works with no network and syncs when it can.

export const API = 'https://baseera-ward.hematechno-baseera.workers.dev';

export type Group = {
  code: string;
  name: string;
  today: string;
  streak: number; // days in a row the whole group finished
  maxMembers?: number;
  limitRange?: { min: number; max: number }; // from the server: 5 up to what the dashboard allows
  ownerCanChange?: boolean; // dashboard switch: when off the owner sees no control at all
  isOwner?: boolean;
  goal?: WardGoal | null;
  share?: number; // pages each member reads today; frozen for the day by the server
  shareNote?: string | null;
  shareFrom?: number | null; // set when today's share differs from yesterday's: the card says so
  membersChangedToday?: boolean; // members joined or left since today's share was frozen: it changes from tomorrow
  progress?: number; // pages the group has read toward the goal
  goalMet?: boolean;
  goalMetAt?: string | null;
  daysLeft?: number | null;
  events?: { type: 'streak_broke' | 'goal_met'; date: string; by?: string; from?: number; to?: number; early?: boolean }[];
  turn: { id: string; name: string } | null;
  members: { id: string; name: string; streak: number; readToday: boolean; last: string | null }[];
};

export type WardGoal = { type: 'khatma' | 'juz' | 'pages'; amount: number; days: number; totalPages?: number };

export const KHATMA_PAGES = 604;
export const PAGES_PER_JUZ = 20;
export const goalPages = (g: WardGoal) => (g.type === 'khatma' ? KHATMA_PAGES : g.type === 'juz' ? g.amount * PAGES_PER_JUZ : g.amount);
// Same arithmetic as the server (it is the one that counts): total pages, split across the members, over the days.
export const sharePerMember = (g: WardGoal, members: number) => Math.max(1, Math.ceil(goalPages(g) / Math.max(1, g.days) / Math.max(1, members)));
export const goalLabel = (g: WardGoal) =>
  g.type === 'khatma' ? `ختمة كاملة في ${g.days.toLocaleString('ar-EG')} يوم` : g.type === 'juz' ? `${g.amount.toLocaleString('ar-EG')} جزء في ${g.days.toLocaleString('ar-EG')} يوم` : `${g.amount.toLocaleString('ar-EG')} صفحة في ${g.days.toLocaleString('ar-EG')} يوم`;

export type GroupPreview = { code: string; name: string; goal: WardGoal | null; members: number; maxMembers: number; share: number; shareIfYouJoin: number; goalMet: boolean };

export type Wird = {
  target: number; // pages a day
  time: string; // 'HH:MM' reminder
  days: Record<string, number>; // date -> pages read
  goals?: Record<string, number>; // date -> the share that applied that day (a group goal changes it only at the daily reset)
  streak: number;
  best: number;
  group: { code: string; memberId: string; name: string; lastSync: number } | null;
  pending?: string[]; // days read while offline, pushed on the next sync
};

const KEY = 'wird-v1';
// The group session is a credential: it is what proves this phone is that member.
// It lives under its own key, which the backup skips, so a shared backup file can
// never carry someone's group identity to another phone.
export const GROUP_KEY = 'wird-group-v1';

export const emptyWird: Wird = { target: 4, time: '21:00', days: {}, streak: 0, best: 0, group: null, pending: [] };

const iso = (d = new Date()) => {
  const x = new Date(d.getTime() - d.getTimezoneOffset() * 60000);
  return x.toISOString().slice(0, 10);
};
export const todayKey = () => iso();
const shift = (day: string, n: number) => {
  const d = new Date(day + 'T12:00:00');
  d.setDate(d.getDate() + n);
  return iso(d);
};

export function streakOf(days: Record<string, number>, target: number, goals?: Record<string, number>) {
  const need = (d: string) => (goals && goals[d] != null ? goals[d] : target);
  const ok = (d: string) => (days[d] || 0) >= need(d) && (days[d] || 0) > 0;
  const t = todayKey();
  let cursor = ok(t) ? t : shift(t, -1);
  let n = 0;
  while (ok(cursor)) {
    n++;
    cursor = shift(cursor, -1);
  }
  return n;
}

export async function loadWird(): Promise<Wird> {
  try {
    const [raw, gRaw] = await Promise.all([AsyncStorage.getItem(KEY), AsyncStorage.getItem(GROUP_KEY)]);
    const w = raw ? (JSON.parse(raw) as Wird) : ({} as Wird);
    const group = gRaw ? JSON.parse(gRaw) : null;
    return { ...emptyWird, ...w, group };
  } catch {
    return { ...emptyWird };
  }
}

export async function saveWird(w: Wird): Promise<Wird> {
  const streak = streakOf(w.days, w.target, w.goals);
  const next = { ...w, streak, best: Math.max(w.best || 0, streak) };
  const { group, ...personal } = next;
  await AsyncStorage.setItem(KEY, JSON.stringify(personal));
  if (group) await AsyncStorage.setItem(GROUP_KEY, JSON.stringify(group));
  else await AsyncStorage.removeItem(GROUP_KEY);
  return next;
}

export async function addPages(w: Wird, pages: number): Promise<Wird> {
  const t = todayKey();
  const next = { ...w, days: { ...w.days, [t]: Math.max(0, (w.days[t] || 0) + pages) } };
  return saveWird(next);
}

async function call(path: string, init?: RequestInit) {
  const res = await fetch(API + path, {
    ...init,
    headers: { 'content-type': 'application/json', ...(init?.headers || {}) },
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error((data as any)?.error || 'network');
  return data;
}

// Invite codes are Latin letters and digits only (BSR + three digits): easy to type on any
// keyboard and to read out loud. Someone may still type «بصيرة742», Arabic-Indic digits or
// lowercase, so the input is normalised here and the code is never shown in Arabic digits.
export function normalizeCode(raw: string): string {
  const s = String(raw || '')
    .replace(/[\u0660-\u0669]/g, (d) => String(d.charCodeAt(0) - 0x0660))
    .replace(/[\u06F0-\u06F9]/g, (d) => String(d.charCodeAt(0) - 0x06F0))
    .replace(/[\s-]+/g, '')
    .trim()
    .toUpperCase();
  const m = s.match(/^(?:بصيرة|BSR)?(\d{3,6})$/);
  return m ? 'BSR' + m[1] : s;
}

export const createGroup = (groupName: string, memberName: string, goal?: WardGoal) =>
  call('/g', { method: 'POST', body: JSON.stringify({ name: groupName, member: memberName, goal }) }) as Promise<{
    code: string;
    memberId: string;
    group: Group;
  }>;

export const joinGroup = (code: string, memberName: string) =>
  call(`/g/${encodeURIComponent(code)}/join`, { method: 'POST', body: JSON.stringify({ name: memberName }) }) as Promise<{
    code: string;
    memberId: string;
    group: Group;
  }>;

// What the person sees BEFORE joining: the goal and their daily share, so no number is a surprise.
export const previewGroup = (code: string) =>
  call(`/g/${encodeURIComponent(code)}/preview`, { method: 'POST', body: '{}' }) as Promise<GroupPreview>;

export const fetchGroup = (code: string, memberId: string) =>
  call(`/g/${encodeURIComponent(code)}?m=${encodeURIComponent(memberId)}`) as Promise<Group>;

// Undo: the member un-marks today. The server recalculates both streaks and tells the group if a streak broke.
export const markUnread = (code: string, memberId: string) =>
  call(`/g/${encodeURIComponent(code)}/unread`, { method: 'POST', body: JSON.stringify({ memberId }) }) as Promise<Group>;

export const markRead = (code: string, memberId: string, date = todayKey()) =>
  call(`/g/${encodeURIComponent(code)}/read`, { method: 'POST', body: JSON.stringify({ memberId, date }) }) as Promise<Group>;

// Only the group owner can move this, and the server clamps it to 5..25 and enforces it.
export const setGroupLimit = (code: string, memberId: string, maxMembers: number) =>
  call(`/g/${encodeURIComponent(code)}/limit`, { method: 'POST', body: JSON.stringify({ memberId, maxMembers }) }) as Promise<Group>;

export const leaveGroup = (code: string, memberId: string) =>
  call(`/g/${encodeURIComponent(code)}/leave`, { method: 'POST', body: JSON.stringify({ memberId }) }) as Promise<Group>;

// Replays reads that happened while the phone had no network.
export async function flushPending(w: Wird): Promise<Wird> {
  if (!w.group || !(w.pending || []).length) return w;
  const left: string[] = [];
  for (const d of w.pending || []) {
    try {
      await markRead(w.group.code, w.group.memberId, d);
    } catch {
      left.push(d);
    }
  }
  return saveWird({ ...w, pending: left });
}
