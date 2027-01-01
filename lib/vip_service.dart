// vip_service.dart
// پەرستاری چاودێری VIP (بڕیاری خاوەن ٢٠٢٧-٠١-٠١):
//   • نەخۆش داوا دەکات: ڕۆژی دەستپێکردن، ١ تا ٣٠ ڕۆژ، تێبینی. ١ ڕۆژ ← ٦ تا ٢٤ کاتژمێر (١٢ و ٢٤ ئەستوور) + کاتژمێری دەستپێکردن
//   • بەڕێوەبەر/ئادمین (canVip) پەیوەندی دەکات، لەسەر نرخ ڕێک دەکەون؛ نرخ تەنها بەڕێوەبەر دایدەنێت (نەخۆش هەرگیز نایبینێت)
//   • پەرستاری یەکەم پلان دەنووسێت (ڕۆژ، شەفتی ١٢ کاتژمێری ٨←٨، یان ٢٤ = ٢ × ١٢) ← بەڕێوەبەر/ئادمین پەسەندی دەکات
//     ← کاتەکان لە خشتەی ڕۆژانەدا دەردەکەون و بۆ هەر پەرستارێک دەنێردرێن (یاسای ٢ کاتژمێر)
//   • گەیشتم / ڕۆیشتم بە GPS؛ کاتژمێر بە سەری کاتژمێر (نزیکترین) هەژمار دەکرێت، نەک بە خولەک.
//     پەرستارێک کە دەمێنێتەوە تا پەرستاری دواتر دێت ← تا کاتی گەیشتنی ئەو بۆی دەژمێردرێت
//   • پارە: یەک نرخ بۆ هەموو شتێک (کرێی ڕێگاش). بە کاتژمێر یان بە ١٢ کاتژمێر. ٪ی پەرستار لە هەر فایلێکدا.
//     ١ ڕۆژ ← دوای ڕۆیشتن واسڵ و داخستن. چەند ڕۆژ ← هەر ٢٤ کاتژمێر جارێک واسڵ؛ دواکەوت ← قەرز، پەرستاری دواتر دەیبینێت و واسڵی دەکات
//     حەقی پەرستار بەپێی کاتژمێرەکانی خۆیەتی (vipWork)، نەک بەپێی ئەوەی پارەکەی وەرگرتووە.

import 'package:cloud_firestore/cloud_firestore.dart';

import 'accounts_service.dart';
import 'app_store.dart';
import 'care_service.dart';
import 'firebase_service.dart';

class VipShift {
  static const sent = 'sent';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  static const arrived = 'arrived';
  static const left = 'left';
  static const cancelled = 'cancelled';
  static const live = [sent, accepted, arrived];
}

class VipService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String type = 'vip';
  static const String serviceName = 'پەرستاری چاودێری VIP';
  static const int shiftHour = 8; // شەفت ٨ بۆ ٨
  static const int minHours = 6;
  static const int maxDays = 30;

  static CollectionReference<Map<String, dynamic>> get shifts => _db.collection('vipShifts');
  static CollectionReference<Map<String, dynamic>> get billing => _db.collection('vipBilling'); // تەنها بەڕێوەبەر و پەرستاری شەفت
  static CollectionReference<Map<String, dynamic>> get work => _db.collection('vipWork'); // کاتژمێرەکانی هەر پەرستارێک
  static CollectionReference<Map<String, dynamic>> notesOf(String caseId) => FirebaseService.cases.doc(caseId).collection('vipNotes');

  static bool isVip(Map<String, dynamic> c) => c['type'] == type;

  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // نزیکترین سەری کاتژمێر: ١٠:١٥ ← ١٠:٠٠، ٩:٥٠ ← ١٠:٠٠
  static DateTime roundHour(DateTime t) {
    final h = DateTime(t.year, t.month, t.day, t.hour);
    return t.minute >= 30 ? h.add(const Duration(hours: 1)) : h;
  }

  static DateTime? ts(dynamic v) => v is Timestamp ? v.toDate() : null;

  // ---------------------------------------------------------------- داواکاری و پلان
  // request / plan: {startDay, days, hours?, startHour?, daily: day|night|full, needs, note}
  static Map<String, dynamic> mapOf(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static bool isHourly(Map<String, dynamic> p) => ((p['days'] as num?) ?? 1).toInt() == 1 && p['hours'] is num;

  // پلانی پەسەندکراو، یان داواکارییەکە ئەگەر هێشتا پلان نییە
  static Map<String, dynamic> effectivePlan(Map<String, dynamic> c) {
    final plan = mapOf(c['vipPlan']);
    if (plan.isNotEmpty && plan['status'] == 'approved') return plan;
    return mapOf(c['vipRequest']);
  }

  static List<(DateTime, DateTime)> slotsOf(Map<String, dynamic> p) {
    final start = ts(p['startDay']);
    if (start == null) return const [];
    final day = dayOnly(start);
    if (isHourly(p)) {
      final from = day.add(Duration(hours: ((p['startHour'] as num?) ?? shiftHour).toInt()));
      return [(from, from.add(Duration(hours: (p['hours'] as num).toInt())))];
    }
    final days = ((p['days'] as num?) ?? 1).toInt().clamp(1, maxDays);
    final daily = (p['daily'] ?? 'day').toString();
    final out = <(DateTime, DateTime)>[];
    for (var i = 0; i < days; i++) {
      final base = day.add(Duration(days: i));
      final dayFrom = base.add(const Duration(hours: shiftHour));
      final nightFrom = base.add(const Duration(hours: shiftHour + 12));
      if (daily == 'day' || daily == 'full') out.add((dayFrom, nightFrom));
      if (daily == 'night' || daily == 'full') out.add((nightFrom, nightFrom.add(const Duration(hours: 12))));
    }
    return out;
  }

  // کاتە نەنێردراوەکانی ئێستا تا ٤٨ کاتژمێری داهاتوو (بۆ خشتەی ڕۆژانە)
  static List<(DateTime, DateTime)> pendingSlots(Map<String, dynamic> c) {
    if (c['status'] == CaseStatus.closed || c['archived'] == true) return const [];
    final plan = mapOf(c['vipPlan']);
    if (plan['status'] != 'approved') return const [];
    final done = ((c['vipDispatched'] as List?) ?? const []).map((e) => e.toString()).toSet();
    final now = DateTime.now();
    final until = now.add(const Duration(hours: 48));
    return slotsOf(plan).where((s) => s.$2.isAfter(now) && s.$1.isBefore(until) && !done.contains(CareService.slotKey(s.$1))).toList();
  }

  static String dailyLabel(String d) => switch (d) {
        'night' => 'شەو (٨ی ئێوارە ← ٨ی بەیانی)',
        'full' => '٢٤ کاتژمێر (٢ × ١٢)',
        _ => 'ڕۆژ (٨ی بەیانی ← ٨ی ئێوارە)',
      };

  static String planText(Map<String, dynamic> p) {
    final start = ts(p['startDay']);
    final parts = <String>[
      if (start != null) 'لە ${AppStore.formatDate(dayOnly(start))}',
      if (isHourly(p))
        '١ ڕۆژ · ${(p['hours'] as num).toInt()} کاتژمێر${p['startHour'] is num ? ' لە ${(p['startHour'] as num).toInt().toString().padLeft(2, '0')}:00' : ''}'
      else ...[
        '${((p['days'] as num?) ?? 1).toInt()} ڕۆژ',
        if (p['daily'] != null) dailyLabel(p['daily'].toString()),
      ],
    ];
    return parts.join(' · ');
  }

  // ---------------------------------------------------------------- پەرستاری یەکەم: پلان ← ڕەزامەندی
  static Future<void> submitPlan(String caseId, Map<String, dynamic> c, Map<String, dynamic> plan, String byName) async {
    await FirebaseService.cases.doc(caseId).update({
      'vipPlan': {
        ...plan,
        'status': 'requested',
        'byUid': FirebaseService.currentUid ?? '',
        'byName': byName,
        'at': Timestamp.now(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('پلانی VIP نووسرا', '${c['patientName'] ?? ''}: ${planText(plan)}', caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: '⭐ پلانی VIP چاوەڕێی ڕەزامەندییە', body: '${c['patientName'] ?? ''} — $byName', caseId: caseId);
  }

  static Future<void> approvePlan(String caseId, Map<String, dynamic> c) async {
    await FirebaseService.cases.doc(caseId).update({
      'vipPlan.status': 'approved',
      'vipPlan.approvedAt': Timestamp.now(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.audit('پەسەندکردنی پلانی VIP', '${c['patientName'] ?? ''}: ${planText(mapOf(c['vipPlan']))}', targetId: caseId);
    final by = (mapOf(c['vipPlan'])['byUid'] ?? '').toString();
    if (by.isNotEmpty) {
      await FirebaseService.notify(recipientUid: by, title: '⭐ پلانی VIP پەسەند کرا', body: (c['patientName'] ?? '').toString(), caseId: caseId);
    }
  }

  // کاتێک پێویست نییە (بۆ نموونە پەرستاری یەکەم پێشتر ئەو کاتەی گرتووە)
  static Future<void> skipSlot(String caseId, DateTime from) =>
      FirebaseService.cases.doc(caseId).update({'vipDispatched': FieldValue.arrayUnion([CareService.slotKey(from)])});

  // ---------------------------------------------------------------- ناردنی شەفت (بەڕێوەبەر/ئادمین)
  static Future<void> dispatch({
    required String caseId,
    required Map<String, dynamic> c,
    required UserAccount staff,
    required DateTime from,
    required DateTime to,
    List<String> slotKeys = const [],
  }) async {
    final opens = from.subtract(const Duration(hours: FirebaseService.staffOpenHoursBefore));
    final ref = shifts.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'caseId': caseId,
      'patientName': c['patientName'] ?? '',
      'patientUid': c['patientUid'] ?? '',
      'staffUid': staff.uid,
      'staffName': staff.name,
      'staffPhone': staff.phone,
      'from': Timestamp.fromDate(from),
      'to': Timestamp.fromDate(to),
      'slotKeys': slotKeys.isEmpty ? [CareService.slotKey(from)] : slotKeys,
      'status': VipShift.sent,
      'dispatchedAt': FieldValue.serverTimestamp(),
      'dispatchedBy': FirebaseService.currentUid ?? '',
    });
    final existing = ts(mapOf(c['vipAccess'])[staff.uid]);
    batch.update(FirebaseService.cases.doc(caseId), {
      // یاسای ٢ کاتژمێر: فایلەکە ٢ کاتژمێر پێش شەفت بۆ پەرستار دەکرێتەوە
      if (existing == null || existing.isAfter(opens)) 'vipAccess.${staff.uid}': Timestamp.fromDate(opens),
      'vipDispatched': FieldValue.arrayUnion(slotKeys.isEmpty ? [CareService.slotKey(from)] : slotKeys),
      if (c['status'] == CaseStatus.newCase) 'status': CaseStatus.assigned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    try {
      await CareService.grantStaffHistory((c['patientUid'] ?? '').toString(), staff.uid, opens);
    } catch (_) {}
    final when = '${AppStore.formatDate(from)} ← ${AppStore.formatDate(to)}';
    await FirebaseService.audit('ناردنی شەفتی VIP', '${c['patientName'] ?? ''} ← ${staff.name} ($when)', targetId: caseId);
    await FirebaseService.notify(recipientUid: staff.uid, title: '⭐ شەفتی VIP بۆ تۆ', body: '${c['patientName'] ?? ''} — $when', caseId: caseId);
  }

  static Future<void> cancelShift(Map<String, dynamic> s) async {
    final staffUid = s['staffUid'].toString();
    await shifts.doc(s['id'].toString()).update({'status': VipShift.cancelled, 'cancelledAt': FieldValue.serverTimestamp()});
    final others = await shifts.where('caseId', isEqualTo: s['caseId']).get();
    final live = others.docs.any((d) => d.id != s['id'] && d.data()['staffUid'] == staffUid && VipShift.live.contains(d.data()['status']));
    await FirebaseService.cases.doc(s['caseId'].toString()).update({
      'vipDispatched': FieldValue.arrayRemove(((s['slotKeys'] as List?) ?? const [])),
      if (!live) 'vipAccess.$staffUid': FieldValue.delete(),
    });
    if (!live) await CareService.revokeStaffHistory((s['patientUid'] ?? '').toString(), staffUid);
    await FirebaseService.audit('هەڵوەشاندنەوەی شەفتی VIP', '${s['patientName'] ?? ''} — ${s['staffName'] ?? ''}', targetId: s['caseId'].toString());
    await FirebaseService.notify(recipientUid: s['staffUid'].toString(), title: 'شەفتی VIP هەڵوەشێنرایەوە', body: (s['patientName'] ?? '').toString(), caseId: s['caseId'].toString());
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyShifts(String uid) => shifts.where('staffUid', isEqualTo: uid).snapshots();
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamShiftsOf(String caseId) => shifts.where('caseId', isEqualTo: caseId).snapshots();
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamOpenVipCases() => FirebaseService.cases.where('type', isEqualTo: type).snapshots();

  // ---------------------------------------------------------------- پەرستار: وەڵام، گەیشتم، ڕۆیشتم
  static Future<void> respond(Map<String, dynamic> s, bool accept, String staffName) async {
    await shifts.doc(s['id'].toString()).update({
      'status': accept ? VipShift.accepted : VipShift.rejected,
      'respondedAt': FieldValue.serverTimestamp(),
    });
    if (!accept) await _dropAccess(s);
    await FirebaseService.activity(accept ? 'قبوڵکردنی شەفتی VIP' : 'ڕەتکردنەوەی شەفتی VIP', '${s['patientName'] ?? ''} — $staffName', caseId: s['caseId'].toString());
    await FirebaseService.notify(
      audience: 'managers',
      title: accept ? '⭐ شەفتی VIP قبوڵ کرا' : '⭐ شەفتی VIP ڕەت کرایەوە',
      body: '$staffName — ${s['patientName'] ?? ''} · ${AppStore.formatTimestamp(s['from'])}',
      caseId: s['caseId'].toString(),
    );
  }

  static Future<void> arrive(Map<String, dynamic> s, String staffName, {double? lat, double? lng}) async {
    final now = DateTime.now();
    final planned = ts(s['from']) ?? now;
    // هاتنی زوو حیساب ناکرێت؛ درەنگ ← لە سەری کاتژمێری گەیشتنەوە
    var countFrom = roundHour(now);
    if (countFrom.isBefore(planned)) countFrom = planned;
    await shifts.doc(s['id'].toString()).update({
      'status': VipShift.arrived,
      'arrivedAt': Timestamp.fromDate(now),
      'countFrom': Timestamp.fromDate(countFrom),
      if (lat != null) 'arriveLat': lat,
      if (lng != null) 'arriveLng': lng,
      'arriveGps': lat != null,
    });
    await FirebaseService.cases.doc(s['caseId'].toString()).update({
      'vipNow.${FirebaseService.currentUid}': {'name': staffName, 'since': Timestamp.fromDate(now), 'countFrom': Timestamp.fromDate(countFrom)},
    });
    await FirebaseService.activity('گەیشتم (VIP)', '${s['patientName'] ?? ''} — $staffName${lat == null ? ' (بێ GPS)' : ''}', caseId: s['caseId'].toString());
    await FirebaseService.notify(audience: 'managers', title: '⭐ پەرستار گەیشت', body: '$staffName — ${s['patientName'] ?? ''}${lat == null ? ' (بێ GPS)' : ''}', caseId: s['caseId'].toString());
  }

  // کاتژمێرەکانی ئەم شەفتە: لە countFrom تا سەری کاتژمێری ڕۆیشتن؛
  // ئەگەر پەرستاری دواتر پێشتر گەیشتبێت ← تا کاتی دەستپێکردنی ئەو
  static (DateTime, DateTime, int) countedHours(Map<String, dynamic> s, Map<String, dynamic> c, DateTime leaveAt) {
    final from = ts(s['countFrom']) ?? roundHour(ts(s['arrivedAt']) ?? leaveAt);
    var to = roundHour(leaveAt);
    final me = (s['staffUid'] ?? '').toString();
    mapOf(c['vipNow']).forEach((uid, v) {
      if (uid == me) return;
      final other = ts(mapOf(v)['countFrom']);
      if (other != null && other.isAfter(from) && other.isBefore(to)) to = other;
    });
    final h = to.difference(from).inMinutes ~/ 60;
    return (from, to, h < 0 ? 0 : h);
  }

  static num hourRate(Map<String, dynamic> b) {
    final rate = (b['rate'] as num?) ?? 0;
    return b['mode'] == 'hour' ? rate : rate / 12;
  }

  // ڕۆیشتم: تۆمارکردنی کاتژمێر و پارەی ئەم شەفتە. دەگەڕێتەوە: (کاتژمێر، بڕ یان null ئەگەر نرخ دانەنراوە)
  static Future<(int, num?)> leave(Map<String, dynamic> s, Map<String, dynamic> c, String staffName, String report, {double? lat, double? lng}) async {
    final now = DateTime.now();
    final (from, to, hours) = countedHours(s, c, now);
    final caseId = s['caseId'].toString();
    final uid = FirebaseService.currentUid ?? '';
    Map<String, dynamic> b = const {};
    try {
      b = (await billing.doc(caseId).get()).data() ?? const {};
    } catch (_) {}
    final priced = ((b['rate'] as num?) ?? 0) > 0;
    final amount = priced ? (hours * hourRate(b)).round() : null;
    final pct = (b['nursePct'] as num?) ?? 0;
    final batch = _db.batch();
    batch.set(work.doc(s['id'].toString()), {
      'caseId': caseId,
      'shiftId': s['id'],
      'patientName': c['patientName'] ?? '',
      'staffUid': uid,
      'staffName': staffName,
      'from': Timestamp.fromDate(from),
      'to': Timestamp.fromDate(to),
      'hours': hours,
      'priced': priced,
      'amount': amount ?? 0,
      'nursePct': pct,
      'nurseShare': priced ? (amount! * pct / 100).round() : 0,
      'month': monthKey(to),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(shifts.doc(s['id'].toString()), {
      'status': VipShift.left,
      'leftAt': Timestamp.fromDate(now),
      'countTo': Timestamp.fromDate(to),
      'hours': hours,
      if (lat != null) 'leaveLat': lat,
      if (lng != null) 'leaveLng': lng,
      'leaveGps': lat != null,
      'report': report,
    });
    batch.set(notesOf(caseId).doc(), {
      'kind': 'report',
      'byUid': uid,
      'byName': staffName,
      'text': report,
      'hours': hours,
      'at': FieldValue.serverTimestamp(),
    });
    if (hours > 0) {
      batch.set(billing.doc(caseId), {
        'chargedHours': FieldValue.increment(hours),
        if (priced) 'charged': FieldValue.increment(amount!),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
    await FirebaseService.cases.doc(caseId).update({'vipNow.$uid': FieldValue.delete()});
    await FirebaseService.activity('ڕۆیشتم (VIP)', '${c['patientName'] ?? ''} — $staffName · $hours کاتژمێر', caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: '⭐ پەرستار ڕۆیشت', body: '$staffName — ${c['patientName'] ?? ''} · $hours کاتژمێر', caseId: caseId);
    return (hours, amount);
  }

  // دوای ڕۆیشتن و واسڵ: ئەگەر شەفتێکی تری ئەم فایلەی نەماوە ← فایلەکە لای دادەخرێت
  static Future<void> release(Map<String, dynamic> s) => _dropAccess(s);

  static Future<bool> _hasOtherLiveShift(Map<String, dynamic> s) async {
    final q = await shifts.where('staffUid', isEqualTo: FirebaseService.currentUid).get();
    return q.docs.any((d) => d.id != s['id'] && d.data()['caseId'] == s['caseId'] && VipShift.live.contains(d.data()['status']));
  }

  static Future<void> _dropAccess(Map<String, dynamic> s) async {
    if (await _hasOtherLiveShift(s)) return;
    final uid = FirebaseService.currentUid ?? '';
    try {
      await FirebaseService.cases.doc(s['caseId'].toString()).update({'vipAccess.$uid': FieldValue.delete()});
    } catch (_) {}
    await CareService.revokeStaffHistory((s['patientUid'] ?? '').toString(), uid);
  }

  // ---------------------------------------------------------------- تێبینی و پێوانەکانی شەفت
  static Future<void> addEntry({
    required String caseId,
    required Map<String, dynamic> c,
    required String byName,
    String staffPhone = '',
    required Map<String, String> vitals,
    required String meds,
    required String note,
  }) async {
    final v = {for (final e in vitals.entries) if (e.value.trim().isNotEmpty) e.key: e.value.trim()};
    await notesOf(caseId).add({
      'kind': 'entry',
      'byUid': FirebaseService.currentUid ?? '',
      'byName': byName,
      if (v.isNotEmpty) 'vitals': v,
      if (meds.trim().isNotEmpty) 'meds': meds.trim(),
      if (note.trim().isNotEmpty) 'text': note.trim(),
      'at': FieldValue.serverTimestamp(),
    });
    if (v.isNotEmpty) {
      final dangers = CareService.vitalDangers(v);
      if (dangers.isNotEmpty) {
        await CareService.raiseAlert(caseId: caseId, c: c, visitId: 'vip', dangers: dangers, staffName: byName, staffPhone: staffPhone, vitals: v);
      }
    }
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamNotes(String caseId) => notesOf(caseId).orderBy('at', descending: true).limit(60).snapshots();

  // ---------------------------------------------------------------- پارە
  static num outstanding(Map<String, dynamic> b) => ((b['charged'] as num?) ?? 0) - ((b['received'] as num?) ?? 0);
  static num outstandingHours(Map<String, dynamic> b) => ((b['chargedHours'] as num?) ?? 0) - ((b['receivedHours'] as num?) ?? 0);

  // پەرستار: واسڵی پارەی وەرنەگیراو (هەمووی، یان ٢٤ کاتژمێری تەواوبوو)
  static Future<String> receipt({
    required String caseId,
    required Map<String, dynamic> c,
    required String staffName,
    required num amount,
    required num hours,
  }) async {
    final no = FirebaseService.newReceiptNo();
    final batch = _db.batch();
    batch.set(FirebaseService.payments.doc(), {
      'caseId': caseId,
      'visitId': 'vip',
      'vip': true,
      'patientUid': c['patientUid'],
      'patientName': c['patientName'],
      'staffUid': FirebaseService.currentUid ?? '',
      'staffName': staffName,
      'service': '⭐ $serviceName',
      'items': [
        {'name': 'چاودێری VIP ($hours کاتژمێر)', 'amount': amount, 'source': 'vip'}
      ],
      'total': amount,
      'received': amount,
      'method': 'cash',
      'receiptNo': no,
      'note': '',
      'autoClosed': false,
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    batch.set(billing.doc(caseId), {
      'received': FieldValue.increment(amount),
      'receivedHours': FieldValue.increment(hours),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
    await FirebaseService.activity('واسڵی VIP $no', '${c['patientName'] ?? ''} — ${amount.toStringAsFixed(0)} دینار ($hours کاتژمێر)', caseId: caseId);
    return no;
  }

  // داخستنی فایل (١ ڕۆژ: پەرستار دوای واسڵ؛ یان بەڕێوەبەر/ئادمین)
  static Future<void> closeCase(String caseId, Map<String, dynamic> c) async {
    await FirebaseService.cases.doc(caseId).update({'status': CaseStatus.closed, 'vipClosedAt': FieldValue.serverTimestamp(), 'updatedAt': FieldValue.serverTimestamp()});
    await FirebaseService.activity('داخستنی فایلی VIP', (c['patientName'] ?? '').toString(), caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: '⭐ فایلی VIP داخرا', body: (c['patientName'] ?? '').toString(), caseId: caseId);
  }

  // بەڕێوەبەر: نرخ (بە کاتژمێر یان بە ١٢ کاتژمێر) و ٪ی پەرستار. کاتژمێرە بێ نرخەکان دووبارە دەژمێردرێنەوە.
  static Future<void> setPricing(String caseId, String patientName, {required String mode, required num rate, required num nursePct}) async {
    final b = {'mode': mode, 'rate': rate, 'nursePct': nursePct};
    await billing.doc(caseId).set({...b, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    final q = await work.where('caseId', isEqualTo: caseId).get();
    num add = 0;
    final batch = _db.batch();
    for (final d in q.docs.where((d) => d.data()['priced'] != true)) {
      final h = (d.data()['hours'] as num?) ?? 0;
      final amount = (h * hourRate(b)).round();
      add += amount;
      batch.update(d.reference, {'priced': true, 'amount': amount, 'nursePct': nursePct, 'nurseShare': (amount * nursePct / 100).round()});
    }
    if (add > 0) batch.set(billing.doc(caseId), {'charged': FieldValue.increment(add)}, SetOptions(merge: true));
    await batch.commit();
    await FirebaseService.audit('نرخی VIP', '$patientName: ${mode == 'hour' ? 'کاتژمێر' : '١٢ کاتژمێر'} ${rate.toStringAsFixed(0)} · پەرستار $nursePct٪', targetId: caseId);
  }

  // ---------------------------------------------------------------- حسابات
  static Future<List<Map<String, dynamic>>> workOfStaff(String uid) async {
    final q = await work.where('staffUid', isEqualTo: uid).get();
    return [for (final d in q.docs) {...d.data(), 'id': d.id}];
  }

  static Future<List<Map<String, dynamic>>> workOfMonth(String key) async {
    final q = await work.where('month', isEqualTo: key).get();
    return [for (final d in q.docs) d.data()];
  }
}
