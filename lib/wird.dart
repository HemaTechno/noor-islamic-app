import 'dart:convert';

import 'package:http/http.dart' as http;

import 'net.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'util.dart' show ar;
import './clock.dart';

// الورد اليومي: الورد الشخصي كله على الموبايل. المجموعة عبارة عن كود دعوة وتوكن عضو؛
// السيرفر شايل بس مين قرا في أي يوم، فالتطبيق شغال من غير نت وبيزامن لما النت يرجع.
const wirdApi = 'https://baseera-ward.hematechno-baseera.workers.dev';
const khatmaPages = 604;
const pagesPerJuz = 20;

String _two(int n) => n.toString().padLeft(2, '0');

/// تاريخ اليوم المحلي بصيغة YYYY-MM-DD.
String todayKey([DateTime? d]) {
  final x = d ?? clockNow();
  return '${x.year}-${_two(x.month)}-${_two(x.day)}';
}

String shiftDay(String day, int n) {
  final p = day.split('-').map(int.parse).toList();
  final d = DateTime(p[0], p[1], p[2], 12).add(Duration(days: n));
  return todayKey(d);
}

class WardGoal {
  final String type; // khatma | juz | pages
  final int amount;
  final int days;
  final int? totalPages;
  const WardGoal({required this.type, this.amount = 1, this.days = 30, this.totalPages});

  factory WardGoal.fromJson(Map<String, dynamic> j) => WardGoal(
        type: '${j['type'] ?? 'khatma'}',
        amount: (j['amount'] as num?)?.toInt() ?? 1,
        days: (j['days'] as num?)?.toInt() ?? 30,
        totalPages: (j['totalPages'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {'type': type, 'amount': amount, 'days': days, if (totalPages != null) 'totalPages': totalPages};

  int get pages => type == 'khatma' ? khatmaPages : type == 'juz' ? amount * pagesPerJuz : amount;
}

/// نفس حساب السيرفر: إجمالي الصفحات، مقسومة على الأعضاء، على عدد الأيام.
int sharePerMember(WardGoal g, int members) {
  final d = g.days <= 0 ? 1 : g.days;
  final m = members <= 0 ? 1 : members;
  final v = (g.pages / d / m).ceil();
  return v < 1 ? 1 : v;
}

String goalLabel(WardGoal g) {
  if (g.type == 'khatma') return 'ختمة كاملة في ${ar(g.days)} يوم';
  if (g.type == 'juz') return '${ar(g.amount)} جزء في ${ar(g.days)} يوم';
  return '${ar(g.amount)} صفحة في ${ar(g.days)} يوم';
}

class GroupMember {
  final String id;
  final String name;
  final int streak;
  final bool readToday;
  final String? last;
  const GroupMember({required this.id, required this.name, this.streak = 0, this.readToday = false, this.last});
  factory GroupMember.fromJson(Map<String, dynamic> j) => GroupMember(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        readToday: j['readToday'] == true,
        last: j['last'] as String?,
      );
}

class GroupEvent {
  final String type; // streak_broke | goal_met
  final String date;
  final String? by;
  final int? from;
  final int? to;
  final bool early;
  const GroupEvent({required this.type, required this.date, this.by, this.from, this.to, this.early = false});
  factory GroupEvent.fromJson(Map<String, dynamic> j) => GroupEvent(
        type: '${j['type'] ?? ''}',
        date: '${j['date'] ?? ''}',
        by: j['by'] as String?,
        from: (j['from'] as num?)?.toInt(),
        to: (j['to'] as num?)?.toInt(),
        early: j['early'] == true,
      );
}

class WardGroup {
  final String code;
  final String name;
  final String today;
  final int streak;
  final int maxMembers;
  final int limitMin;
  final int limitMax;
  final bool ownerCanChange;
  final bool isOwner;
  final WardGoal? goal;
  final int? share;
  final String? shareNote;
  final int? shareFrom;
  final bool membersChangedToday;
  final int progress;
  final bool goalMet;
  final String? goalMetAt;
  final int? daysLeft;
  final List<GroupEvent> events;
  final String? turnId;
  final String? turnName;
  final List<GroupMember> members;

  const WardGroup({
    required this.code,
    required this.name,
    this.today = '',
    this.streak = 0,
    this.maxMembers = 10,
    this.limitMin = 5,
    this.limitMax = 25,
    this.ownerCanChange = true,
    this.isOwner = false,
    this.goal,
    this.share,
    this.shareNote,
    this.shareFrom,
    this.membersChangedToday = false,
    this.progress = 0,
    this.goalMet = false,
    this.goalMetAt,
    this.daysLeft,
    this.events = const [],
    this.turnId,
    this.turnName,
    this.members = const [],
  });

  factory WardGroup.fromJson(Map<String, dynamic> j) {
    final lr = j['limitRange'] as Map<String, dynamic>?;
    final turn = j['turn'] as Map<String, dynamic>?;
    final goal = j['goal'] as Map<String, dynamic>?;
    return WardGroup(
      code: '${j['code'] ?? ''}',
      name: '${j['name'] ?? ''}',
      today: '${j['today'] ?? ''}',
      streak: (j['streak'] as num?)?.toInt() ?? 0,
      maxMembers: (j['maxMembers'] as num?)?.toInt() ?? 10,
      limitMin: (lr?['min'] as num?)?.toInt() ?? 5,
      limitMax: (lr?['max'] as num?)?.toInt() ?? 25,
      ownerCanChange: j['ownerCanChange'] != false,
      isOwner: j['isOwner'] == true,
      goal: goal == null ? null : WardGoal.fromJson(goal),
      share: (j['share'] as num?)?.toInt(),
      shareNote: j['shareNote'] as String?,
      shareFrom: (j['shareFrom'] as num?)?.toInt(),
      membersChangedToday: j['membersChangedToday'] == true,
      progress: (j['progress'] as num?)?.toInt() ?? 0,
      goalMet: j['goalMet'] == true,
      goalMetAt: j['goalMetAt'] as String?,
      daysLeft: (j['daysLeft'] as num?)?.toInt(),
      events: ((j['events'] as List?) ?? const []).map((e) => GroupEvent.fromJson(e as Map<String, dynamic>)).toList(),
      turnId: turn?['id'] as String?,
      turnName: turn?['name'] as String?,
      members: ((j['members'] as List?) ?? const []).map((m) => GroupMember.fromJson(m as Map<String, dynamic>)).toList(),
    );
  }
}

class GroupPreview {
  final String code;
  final String name;
  final WardGoal? goal;
  final int members;
  final int maxMembers;
  final int share;
  final int shareIfYouJoin;
  final bool goalMet;
  const GroupPreview({
    required this.code,
    required this.name,
    this.goal,
    this.members = 1,
    this.maxMembers = 10,
    this.share = 0,
    this.shareIfYouJoin = 0,
    this.goalMet = false,
  });
  factory GroupPreview.fromJson(Map<String, dynamic> j) => GroupPreview(
        code: '${j['code'] ?? ''}',
        name: '${j['name'] ?? ''}',
        goal: j['goal'] == null ? null : WardGoal.fromJson(j['goal'] as Map<String, dynamic>),
        members: (j['members'] as num?)?.toInt() ?? 1,
        maxMembers: (j['maxMembers'] as num?)?.toInt() ?? 10,
        share: (j['share'] as num?)?.toInt() ?? 0,
        shareIfYouJoin: (j['shareIfYouJoin'] as num?)?.toInt() ?? 0,
        goalMet: j['goalMet'] == true,
      );
}

class GroupLink {
  final String code;
  final String memberId;
  final WardGroup group;
  const GroupLink({required this.code, required this.memberId, required this.group});
}

class Wird {
  int target; // صفحات في اليوم
  String time; // 'HH:MM' للتذكير
  Map<String, int> days;
  Map<String, int> goals; // يوم -> النصيب اللي كان مطلوب فيه
  int streak;
  int best;
  ({String code, String memberId, String name, int lastSync})? group;
  List<String> pending;

  Wird({
    this.target = 4,
    this.time = '21:00',
    Map<String, int>? days,
    Map<String, int>? goals,
    this.streak = 0,
    this.best = 0,
    this.group,
    List<String>? pending,
  })  : days = days ?? {},
        goals = goals ?? {},
        pending = pending ?? [];

  int pagesOn(String d) => days[d] ?? 0;

  Wird copy() => Wird(
        target: target,
        time: time,
        days: Map<String, int>.from(days),
        goals: Map<String, int>.from(goals),
        streak: streak,
        best: best,
        group: group,
        pending: List<String>.from(pending),
      );

  Map<String, dynamic> toJson() => {
        'target': target,
        'time': time,
        'days': days,
        'goals': goals,
        'streak': streak,
        'best': best,
        'pending': pending,
      };

  factory Wird.fromJson(Map<String, dynamic> j) => Wird(
        target: (j['target'] as num?)?.toInt() ?? 4,
        time: '${j['time'] ?? '21:00'}',
        days: ((j['days'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', (v as num).toInt())),
        goals: ((j['goals'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', (v as num).toInt())),
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        best: (j['best'] as num?)?.toInt() ?? 0,
        pending: ((j['pending'] as List?) ?? const []).map((e) => '$e').toList(),
      );
}

const _wirdKey = 'wird-v1';
const _groupKey = 'wird-group-v1';

int streakOf(Map<String, int> days, int target, Map<String, int> goals) {
  int need(String d) => goals[d] ?? target;
  // اليوم بيتحسب كامل لما الهدف اليومي كله يخلص. لو مفيش هدف (صفر) مفيش يوم كامل،
  // عشان مايبقاش أي صفحة واحدة بتفتح استريك من غير هدف.
  bool ok(String d) {
    final n = need(d);
    if (n <= 0) return false;
    return (days[d] ?? 0) >= n;
  }
  final t = todayKey();
  var cursor = ok(t) ? t : shiftDay(t, -1);
  var n = 0;
  while (ok(cursor)) {
    n++;
    cursor = shiftDay(cursor, -1);
  }
  return n;
}

Future<Wird> loadWird() async {
  try {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_wirdKey);
    final gRaw = p.getString(_groupKey);
    final w = raw == null ? Wird() : Wird.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    if (gRaw != null) {
      final g = jsonDecode(gRaw) as Map<String, dynamic>;
      w.group = (
        code: '${g['code'] ?? ''}',
        memberId: '${g['memberId'] ?? ''}',
        name: '${g['name'] ?? ''}',
        lastSync: (g['lastSync'] as num?)?.toInt() ?? 0,
      );
    }
    return w;
  } catch (_) {
    return Wird();
  }
}

Future<Wird> saveWird(Wird w) async {
  final streak = streakOf(w.days, w.target, w.goals);
  w.streak = streak;
  if (streak > w.best) w.best = streak;
  final p = await SharedPreferences.getInstance();
  await p.setString(_wirdKey, jsonEncode(w.toJson()));
  final g = w.group;
  if (g != null) {
    await p.setString(_groupKey, jsonEncode({'code': g.code, 'memberId': g.memberId, 'name': g.name, 'lastSync': g.lastSync}));
  } else {
    await p.remove(_groupKey);
  }
  return w;
}

Future<Wird> addPages(Wird w, int pages) async {
  final t = todayKey();
  final cur = w.days[t] ?? 0;
  final next = cur + pages;
  w.days[t] = next < 0 ? 0 : next;
  return saveWird(w);
}

class WirdApiError implements Exception {
  final String message;
  WirdApiError(this.message);
  @override
  String toString() => message;
}

Future<Map<String, dynamic>> _call(String path, {String method = 'GET', Map<String, dynamic>? body}) async {
  final uri = Uri.parse('$wirdApi$path');
  final headers = {'content-type': 'application/json'};
  late http.Response res;
  try {
    final payload = jsonEncode(body ?? const <String, dynamic>{});
    res = method == 'GET'
        ? (await getWithRetry(uri, headers: headers, timeout: const Duration(seconds: 15)) ??
            await http.get(uri, headers: headers).timeout(const Duration(seconds: 15)))
        : await http.post(uri, headers: headers, body: payload).timeout(const Duration(seconds: 15));
  } catch (_) {
    throw WirdApiError('network');
  }
  Map<String, dynamic> data = {};
  try {
    final decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic>) data = decoded;
  } catch (_) {}
  if (res.statusCode < 200 || res.statusCode >= 300) {
    throw WirdApiError('${data['error'] ?? 'network'}');
  }
  return data;
}

// أكواد الدعوة حروف لاتينية وأرقام بس (BSR + تلات أرقام). حد ممكن يكتب «بصيرة742»
// أو أرقام عربية أو حروف صغيرة، فالمدخل بيتظبط هنا والكود مايتعرضش أبدًا بأرقام عربية.
String normalizeCode(String raw) {
  var s = raw;
  s = s.replaceAllMapped(RegExp(r'[\u0660-\u0669]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');
  s = s.replaceAllMapped(RegExp(r'[\u06F0-\u06F9]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}');
  s = s.replaceAll(RegExp(r'[\s-]+'), '').trim().toUpperCase();
  final m = RegExp(r'^(?:بصيرة|BSR)?(\d{3,6})$').firstMatch(s);
  return m != null ? 'BSR${m[1]}' : s;
}

bool isCode(String c) => RegExp(r'^BSR\d{3,6}$').hasMatch(c);

Future<GroupLink> createGroup(String groupName, String memberName, WardGoal goal) async {
  final j = await _call('/g', method: 'POST', body: {'name': groupName, 'member': memberName, 'goal': goal.toJson()});
  return GroupLink(code: '${j['code']}', memberId: '${j['memberId']}', group: WardGroup.fromJson(j['group'] as Map<String, dynamic>));
}

Future<GroupLink> joinGroup(String code, String memberName) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}/join', method: 'POST', body: {'name': memberName});
  return GroupLink(code: '${j['code']}', memberId: '${j['memberId']}', group: WardGroup.fromJson(j['group'] as Map<String, dynamic>));
}

Future<GroupPreview> previewGroup(String code) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}/preview', method: 'POST', body: const {});
  return GroupPreview.fromJson(j);
}

Future<WardGroup> fetchGroup(String code, String memberId) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}?m=${Uri.encodeComponent(memberId)}');
  return WardGroup.fromJson(j);
}

Future<WardGroup> markRead(String code, String memberId, [String? date]) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}/read', method: 'POST', body: {'memberId': memberId, 'date': date ?? todayKey()});
  return WardGroup.fromJson(j);
}

Future<WardGroup> markUnread(String code, String memberId) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}/unread', method: 'POST', body: {'memberId': memberId});
  return WardGroup.fromJson(j);
}

Future<WardGroup> setGroupLimit(String code, String memberId, int maxMembers) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}/limit', method: 'POST', body: {'memberId': memberId, 'maxMembers': maxMembers});
  return WardGroup.fromJson(j);
}

Future<WardGroup> leaveGroup(String code, String memberId) async {
  final j = await _call('/g/${Uri.encodeComponent(code)}/leave', method: 'POST', body: {'memberId': memberId});
  return WardGroup.fromJson(j);
}

// بيعيد إرسال القراءات اللي حصلت وقت ما كان مفيش نت.
Future<Wird> flushPending(Wird w) async {
  final g = w.group;
  if (g == null || w.pending.isEmpty) return w;
  final left = <String>[];
  for (final d in List<String>.from(w.pending)) {
    try {
      await markRead(g.code, g.memberId, d);
    } catch (_) {
      left.add(d);
    }
  }
  w.pending = left;
  return saveWird(w);
}
