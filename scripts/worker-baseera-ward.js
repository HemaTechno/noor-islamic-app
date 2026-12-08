// Baseera — الورد اليومي groups.
//
// One Durable Object per group: every write to a group runs single-threaded inside
// that object, so two members finishing at the same moment can never overwrite each
// other (a plain read-modify-write on KV could). The invite code only lets someone
// join; reading or writing a group needs that member's own token.
const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-headers': 'content-type',
  'access-control-allow-methods': 'GET,POST,OPTIONS',
};
const json = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { 'content-type': 'application/json', ...CORS } });
const today = () => new Date().toISOString().slice(0, 10);
const ALPHA = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const rnd = (n) => {
  let s = '';
  for (let i = 0; i < n; i++) s += ALPHA[Math.floor(Math.random() * ALPHA.length)];
  return s;
};
// Invite codes are Latin letters and digits only: easy to type on any keyboard and to
// read out loud. «بصيرة» is still accepted when someone types it.
const CODE_WORD = 'BSR';
const MIN_MEMBERS = 5;
const MAX_MEMBERS = 25;
const DEFAULT_MEMBERS = 10;
// 3 digits after the word: short enough to say out loud, and the app shows them in
// Arabic-Indic digits while the wire format stays plain ASCII digits.
const digits = (n) => {
  let s = '';
  for (let i = 0; i < n; i++) s += String(Math.floor(Math.random() * 10));
  return s;
};
// Accepts «بصيرة742», «742», Arabic-Indic digits, spaces, and the old 6-character codes.
const normalizeCode = (raw) => {
  const s = String(raw == null ? '' : raw)
    .trim()
    .replace(/[\u0660-\u0669]/g, (d) => String(d.charCodeAt(0) - 0x0660))
    .replace(/[\u06F0-\u06F9]/g, (d) => String(d.charCodeAt(0) - 0x06F0))
    .replace(/[\s-]+/g, '')
    .toUpperCase();
  // typed by hand: «بصيرة742», «742», or the Latin form the app shows
  const m = s.match(/^(?:بصيرة|BSR)?(\d{3,6})$/);
  return m ? CODE_WORD + m[1] : s;
};

const clean = (v, n) => String(v == null ? '' : v).replace(/\s+/g, ' ').trim().slice(0, n);

// Public handle for a member. The real member id is the caller's secret token: it is
// handed to its owner once, and a group view only ever carries this derived handle, so
// holding the invite code can never give anyone else's credential.
const pub = (id) => {
  let h = 2166136261;
  for (let i = 0; i < id.length; i++) h = ((h ^ id.charCodeAt(i)) * 16777619) >>> 0;
  return 'm' + h.toString(36);
};
const back = (d, n) => new Date(Date.parse(d) - n * 86400000).toISOString().slice(0, 10);

function streak(member) {
  const days = new Set(member.days || []);
  const t = today();
  let cursor = days.has(t) ? t : back(t, 1);
  let n = 0;
  while (days.has(cursor)) {
    n++;
    cursor = back(cursor, 1);
  }
  return n;
}


// ---- the ward goal -------------------------------------------------------------
// The creator picks a goal (a full khatma, N juz, or N pages) and the number of days.
// The group's total pages are split across the members, and that daily share is FROZEN for
// the day: it is recomputed only the first time the group is touched on a new day, never
// mid-day, so someone who already read is never suddenly short because a member joined.
const KHATMA_PAGES = 604;
const PAGES_PER_JUZ = 20; // the standard 604-page mushaf: 30 juz of 20 pages (the first and last are a little shorter)
const LEGACY_SHARE = 4;   // groups made before goals existed keep their old fixed share
const daysBetween = (a, b) => Math.max(0, Math.round((Date.parse(b) - Date.parse(a)) / 86400000));

function parseGoal(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const type = String(raw.type || '');
  const days = Math.round(Number(raw.days));
  let amount = Math.round(Number(raw.amount));
  if (!['khatma', 'juz', 'pages'].includes(type)) return null;
  if (!Number.isFinite(days) || days < 1 || days > 365) return null;
  let total;
  if (type === 'khatma') { amount = 1; total = KHATMA_PAGES; }
  else if (type === 'juz') { if (!Number.isFinite(amount) || amount < 1 || amount > 30) return null; total = amount * PAGES_PER_JUZ; }
  else { if (!Number.isFinite(amount) || amount < 1 || amount > KHATMA_PAGES) return null; total = amount; }
  return { type, amount, days, totalPages: total };
}

// pages each member reads today if the group has `members` people, given what is left
function computeShare(group, members) {
  const g = group.goal;
  if (!g) return LEGACY_SHARE;
  if (group.goalMetAt) return 0;
  const remaining = Math.max(0, g.totalPages - (group.progress || 0));
  const left = Math.max(1, g.days - daysBetween(group.startDate || today(), today()));
  return Math.max(1, Math.ceil(remaining / left / Math.max(1, members)));
}

// Freezes today's share the first time anyone touches the group on a new day.
function rollDay(group) {
  const t = today();
  if (group.share && group.share.day === t) return false;
  group.share = { day: t, value: computeShare(group, group.members.length) };
  return true;
}

const shareToday = (group) => (group.share ? group.share.value : computeShare(group, group.members.length));

export class Group {
  constructor(state) {
    this.state = state;
  }

  async load() {
    return (await this.state.storage.get('g')) || null;
  }

  async fetch(req) {
    const url = new URL(req.url);
    const action = url.pathname.replace(/^\/+/, '');
    let body = {};
    if (req.method === 'POST') {
      try {
        body = await req.json();
      } catch {
        body = {};
      }
    }
    let group = await this.load();

    if (action === 'init') {
      if (group) return json({ error: 'code_taken' }, 409);
      const name = clean(body.name, 40) || 'ورد';
      const memberName = clean(body.member, 24) || 'أنا';
      const member = { id: rnd(16), name: memberName, joinedAt: Date.now(), days: [] };
      const goal = parseGoal(body.goal);
      if (body.goal && !goal) return json({ error: 'bad_goal' }, 400);
      group = { name, createdAt: Date.now(), ownerId: member.id, maxMembers: DEFAULT_MEMBERS, members: [member], goal, startDate: today(), progress: 0, events: [] };
      rollDay(group);
      await this.state.storage.put('g', group);
      return json({ code: body.code, memberId: member.id, group: view(body.code, group, member.id) });
    }

    if (!group) return json({ error: 'not_found' }, 404);

    if (rollDay(group)) await this.state.storage.put('g', group);

    // Shown to anyone with the code BEFORE joining, so nobody is surprised by a number.
    // It carries no member tokens and no member names.
    if (action === 'preview') {
      const next = group.goal ? computeShare(group, group.members.length + 1) : LEGACY_SHARE;
      return json({
        code: body.code, name: group.name, goal: group.goal || null,
        members: group.members.length, maxMembers: groupLimit(group),
        share: shareToday(group), shareIfYouJoin: next, goalMet: !!group.goalMetAt,
      });
    }

    // the invite code alone only lets someone join
    if (action === 'join') {
      const name = clean(body.name, 24);
      if (!name) return json({ error: 'name_required' }, 400);
      const limit = groupLimit(group);
      if (group.members.length >= limit) return json({ error: 'group_full', maxMembers: limit }, 403);
      const member = { id: rnd(16), name, joinedAt: Date.now(), days: [] };
      group.members.push(member);
      await this.state.storage.put('g', group);
      return json({ code: body.code, memberId: member.id, group: view(body.code, group, member.id) });
    }

    // everything else needs the caller's own token
    const member = group.members.find((x) => x.id === body.memberId);
    if (!member) return json({ error: 'unknown_member' }, 403);

    if (action === 'view') return json(view(body.code, group, member.id));

    if (action === 'read') {
      const d = today();
      const had = (member.days || []).includes(d);
      if (!had) {
        member.days = [...new Set([...(member.days || []), d])].sort().slice(-120);
        member.log = { ...(member.log || {}), [d]: shareToday(group) };
        group.progress = (group.progress || 0) + shareToday(group);
        if (group.goal && !group.goalMetAt && group.progress >= group.goal.totalPages) {
          group.goalMetAt = d;
          group.events = [...(group.events || []), { type: 'goal_met', date: d, early: daysBetween(group.startDate || d, d) < group.goal.days - 1 }].slice(-8);
        }
      }
      await this.state.storage.put('g', group);
      return json(view(body.code, group, member.id));
    }

    // Undo: the member un-marks today. The streaks are computed from the days themselves, so
    // they recalculate on their own. If this breaks a group streak that was alive, the group is
    // told in the view, once and in plain words. Nothing is corrected silently.
    if (action === 'unread') {
      const d = today();
      if (!(member.days || []).includes(d)) return json(view(body.code, group, member.id));
      const before = groupStreak(group);
      member.days = (member.days || []).filter((x) => x !== d);
      const pages = (member.log && member.log[d]) || 0;
      if (member.log) delete member.log[d];
      group.progress = Math.max(0, (group.progress || 0) - pages);
      if (group.goalMetAt && group.progress < (group.goal ? group.goal.totalPages : 0)) group.goalMetAt = null;
      const after = groupStreak(group);
      if (before > after) {
        group.events = [...(group.events || []), { type: 'streak_broke', date: d, by: member.name, from: before, to: after }].slice(-8);
      }
      await this.state.storage.put('g', group);
      return json(view(body.code, group, member.id));
    }

    // The owner changes the member limit from the group card. The server is the one that
    // enforces it, so the UI can never be the only thing holding the line.
    if (action === 'limit') {
      if (ownerId(group) !== member.id) return json({ error: 'not_owner' }, 403);
      const want = Math.round(Number(body.maxMembers));
      if (!Number.isFinite(want)) return json({ error: 'bad_limit' }, 400);
      group.maxMembers = Math.max(MIN_MEMBERS, Math.min(MAX_MEMBERS, want));
      await this.state.storage.put('g', group);
      return json(view(body.code, group, member.id));
    }

    if (action === 'leave') {
      group.members = group.members.filter((x) => x.id !== member.id);
      if (!group.members.length) {
        await this.state.storage.deleteAll();
        return json({ ok: true, deleted: true });
      }
      await this.state.storage.put('g', group);
      return json(view(body.code, group, member.id));
    }

    return json({ error: 'bad_request' }, 400);
  }
}

// Consecutive days on which every member of the group read. One member missing a day
// breaks it, which is what makes the group streak mean something.
const groupLimit = (group) => Math.max(MIN_MEMBERS, Math.min(MAX_MEMBERS, Number(group.maxMembers) || DEFAULT_MEMBERS));
// Groups made before the limit existed have no ownerId: the first member owns them.
const ownerId = (group) => group.ownerId || (group.members[0] && group.members[0].id) || '';

function groupStreak(group) {
  const allRead = (d) => group.members.length > 0 && group.members.every((m) => (m.days || []).includes(d));
  const t = today();
  let cursor = allRead(t) ? t : back(t, 1);
  let n = 0;
  while (allRead(cursor)) {
    n++;
    cursor = back(cursor, 1);
  }
  return n;
}

function view(code, group, viewerId) {
  const t = today();
  const idx = Math.floor(Date.parse(t) / 86400000) % group.members.length;
  const turn = group.members[idx] || null;
  return {
    code,
    name: group.name,
    today: t,
    streak: groupStreak(group),
    maxMembers: groupLimit(group),
    isOwner: ownerId(group) === viewerId,
    goal: group.goal || null,
    share: shareToday(group),
    shareNote: group.goal ? 'يتغيّر مع بداية اليوم الجاي بس' : null,
    progress: group.progress || 0,
    goalMet: !!group.goalMetAt,
    goalMetAt: group.goalMetAt || null,
    daysLeft: group.goal ? Math.max(0, group.goal.days - daysBetween(group.startDate || t, t)) : null,
    events: (group.events || []).slice(-3),
    // the caller's own turn keeps their id, so the app can tell it is their turn
    turn: turn ? { id: turn.id === viewerId ? turn.id : pub(turn.id), name: turn.name } : null,
    members: group.members.map((m) => ({
      id: pub(m.id),
      name: m.name,
      streak: streak(m),
      readToday: (m.days || []).includes(t),
      last: (m.days || []).slice(-1)[0] || null,
    })),
  };
}

export default {
  async fetch(req, env) {
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    const url = new URL(req.url);
    let path = url.pathname.replace(/\/+$/, '');
    try {
      path = decodeURIComponent(path);
    } catch {}
    let body = {};
    if (req.method === 'POST') {
      try {
        body = await req.json();
      } catch {
        body = {};
      }
    }

    if (path === '' || path === '/') return json({ ok: true, service: 'baseera-ward', version: 7, storage: 'durable-object' });

    if (path === '/g' && req.method === 'POST') {
      for (let i = 0; i < 5; i++) {
        const code = CODE_WORD + digits(3);
        const stub = env.GROUP.get(env.GROUP.idFromName(code));
        const res = await stub.fetch(`https://group/init`, {
          method: 'POST',
          body: JSON.stringify({ ...body, code }),
          headers: { 'content-type': 'application/json' },
        });
        if (res.status !== 409) {
          const data = await res.json();
          return json(data, res.status);
        }
      }
      return json({ error: 'no_code' }, 500);
    }

    const m = path.match(/^\/g\/([^/]{3,24})(?:\/([a-z]+))?$/);
    if (m) {
      const code = normalizeCode(m[1]);
      if (!code) return json({ error: 'bad_code' }, 400);
      const action = m[2] || (req.method === 'GET' ? 'view' : '');
      if (!action) return json({ error: 'bad_request' }, 400);
      const payload = { ...body, code, memberId: body.memberId || url.searchParams.get('m') || '' };
      const stub = env.GROUP.get(env.GROUP.idFromName(code));
      const res = await stub.fetch(`https://group/${action}`, {
        method: 'POST',
        body: JSON.stringify(payload),
        headers: { 'content-type': 'application/json' },
      });
      return json(await res.json(), res.status);
    }

    return json({ error: 'bad_request' }, 400);
  },
};
