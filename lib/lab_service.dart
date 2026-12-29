// lab_service.dart
// بەشی تاقیگە (بڕیاری خاوەن پڕۆژە ٢٠٢٦-١٢-٢٨):
//   • هەر فەحسێک: یەکە، ئاستی ئاسایی (پیاو/ئافرەت)، ئاستی مەترسیدار، جۆری نموونە و تیوب، ئامادەکاری، کاتی ئەنجام
//     — تاقیگە خۆی دەیاننووسێت؛ نرخ تەنها بەڕێوەبەر
//   • پەرستار نموونە وەردەگرێت (کۆدی V-xxxxx) و خۆی دەیگەیەنێتە تاقیگە
//   • تاقیگە ناوی نەخۆش نابینێت: تەنها کۆد، تەمەن، ڕەگەز و فەحسەکان (labSamples/{caseId})
//   • نموونەی خراپ ← بەڕێوەبەر پەرستار دەنێرێتەوە بێ پارەی نوێ؛ ئەگەر خەتای پەرستار بوو بڕینی پارە
//   • بەڕێوەبەر بە یەک دوگمە پەسەند دەکات و دەینێرێت بۆ نەخۆش (و دکتۆری پەیوەست)
//   • حیسابی تاقیگە: نرخی فەحسە ئەنجامدراوەکان، ٪ بۆ تاقیگە و ٪ بۆ ئەپەکە؛ سەری مانگ بەڕێوەبەر دەینێرێت ← سفر

import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'accounts_service.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'firebase_service.dart';

class LabRef {
  final String id;
  final String name;
  final Map<String, dynamic> d;
  LabRef(this.id, this.name, this.d);

  String get unit => (d['unit'] ?? '').toString();
  num? _n(String k) => d[k] is num ? d[k] as num : num.tryParse((d[k] ?? '').toString());
  num? low(String gender) => (gender == 'female' || gender == 'ئافرەت' || gender == 'مێ') && _n('lowF') != null ? _n('lowF') : _n('low');
  num? high(String gender) => (gender == 'female' || gender == 'ئافرەت' || gender == 'مێ') && _n('highF') != null ? _n('highF') : _n('high');
  num? get critLow => _n('critLow');
  num? get critHigh => _n('critHigh');
  String get sample => (d['sample'] ?? '').toString();
  String get tube => (d['tube'] ?? '').toString();
  String get prep => (d['prep'] ?? '').toString();
  num? get hours => _n('hours');
}

class LabService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get samples => _db.collection('labSamples');
  static CollectionReference<Map<String, dynamic>> get payouts => _db.collection('labPayouts');

  // دۆخەکانی نموونە
  static const taken = 'taken'; // پەرستار وەریگرت
  static const delivered = 'delivered'; // پەرستار گەیاندیە تاقیگە
  static const received = 'received'; // تاقیگە وەریگرت
  static const results = 'results'; // ئەنجام نێردرا بۆ بەڕێوەبەر
  static const rejected = 'rejected'; // نموونە خراپ بوو
  static const recollect = 'recollect'; // پەرستار نێردرایەوە
  static const done = 'done'; // بۆ نەخۆش نێردرا

  static String newCode() => 'V-${(DateTime.now().millisecondsSinceEpoch % 100000).toString().padLeft(5, '0')}${Random().nextInt(10)}';

  static Future<Map<String, LabRef>> refs() async {
    final q = await FirebaseService.labTests.get();
    return {for (final d in q.docs) d.id: LabRef(d.id, (d.data()['name'] ?? '').toString(), d.data())};
  }

  // نرخ یان ئاستی ئاسایی نوێ دەکرێتەوە (تاقیگە یان بەڕێوەبەر؛ نرخ لە labPrices و تەنها بەڕێوەبەر)
  static Future<void> saveRef(String id, Map<String, dynamic> data, String byName) async {
    await FirebaseService.labTests.doc(id).update({...data, 'refUpdatedAt': FieldValue.serverTimestamp(), 'refUpdatedBy': byName});
    await FirebaseService.activity('ئاستی ئاسایی فەحس', '${data['name'] ?? id} — $byName');
  }

  // ئەنجام: H بەرز، L نزم، HH / LL مەترسیدار
  static String flag(LabRef? r, String value, String gender) {
    if (r == null) return '';
    final v = num.tryParse(AppStore.normalizeDigits(value.trim()).replaceAll(',', '.'));
    if (v == null) return '';
    if (r.critHigh != null && v >= r.critHigh!) return 'HH';
    if (r.critLow != null && v <= r.critLow!) return 'LL';
    final hi = r.high(gender), lo = r.low(gender);
    if (hi != null && v > hi) return 'H';
    if (lo != null && v < lo) return 'L';
    return '';
  }

  static String rangeText(LabRef? r, String gender) {
    if (r == null) return '';
    final lo = r.low(gender), hi = r.high(gender);
    String f(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();
    if (lo != null && hi != null) return '${f(lo)} – ${f(hi)}';
    if (hi != null) return '< ${f(hi)}';
    if (lo != null) return '> ${f(lo)}';
    return '';
  }

  // ---------------------------------------------------------------- پەرستار
  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamSample(String caseId) => samples.doc(caseId).snapshots();

  static Future<void> markTaken({required String caseId, required Map<String, dynamic> c, required String staffName}) async {
    final ids = ((c['labTestIds'] as List?) ?? const []).map((e) => e.toString()).toList();
    final names = ((c['labTests'] as List?) ?? c['services'] as List? ?? const []).map((e) => e.toString()).toList();
    final prices = <String, num>{};
    try {
      for (final id in ids) {
        final p = (await FirebaseService.labPrices.doc(id).get()).data()?['price'];
        if (p is num) prices[id] = p;
      }
    } catch (_) {}
    final tests = [
      for (var i = 0; i < names.length; i++)
        {'id': i < ids.length ? ids[i] : '', 'name': names[i], 'price': i < ids.length ? (prices[ids[i]] ?? 0) : 0},
    ];
    await samples.doc(caseId).set({
      'caseId': caseId,
      'code': newCode(),
      'age': (c['age'] ?? '').toString(),
      'gender': (c['gender'] ?? '').toString(),
      'tests': tests,
      'amount': tests.fold<num>(0, (s, t) => s + ((t['price'] as num?) ?? 0)),
      'status': taken,
      'takenByUid': FirebaseService.currentUid ?? '',
      'takenByName': staffName,
      'takenAt': FieldValue.serverTimestamp(),
      'recollectCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    await FirebaseService.activity('وەرگرتنی نموونەی تاقیگە', '${c['patientName'] ?? ''} — $staffName', caseId: caseId);
  }

  static Future<void> markDelivered(String caseId, Map<String, dynamic> s, String staffName) async {
    await samples.doc(caseId).update({'status': delivered, 'deliveredAt': FieldValue.serverTimestamp()});
    await FirebaseService.activity('گەیاندنی نموونە بە تاقیگە', '${s['code'] ?? ''} — $staffName', caseId: caseId);
  }

  // پەرستاری نێردراوە بۆ دووبارە وەرگرتن: بێ واسڵ
  static Future<void> markRecollected(String caseId, Map<String, dynamic> s, String staffName) async {
    await samples.doc(caseId).update({
      'status': delivered,
      'takenByUid': FirebaseService.currentUid ?? '',
      'takenByName': staffName,
      'takenAt': FieldValue.serverTimestamp(),
      'deliveredAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('نموونە دووبارە وەرگیرا و نێردرا', '${s['code'] ?? ''} — $staffName', caseId: caseId);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyUndelivered(String uid) =>
      samples.where('takenByUid', isEqualTo: uid).where('status', isEqualTo: taken).snapshots();

  // ---------------------------------------------------------------- تاقیگە
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamOpen() =>
      samples.where('status', whereIn: [taken, delivered, received, recollect]).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAll() => samples.orderBy('createdAt', descending: true).limit(150).snapshots();

  static Future<void> labReceived(String caseId, Map<String, dynamic> s, String labName) async {
    await samples.doc(caseId).update({'status': received, 'receivedAt': FieldValue.serverTimestamp(), 'labName': labName});
    await FirebaseService.activity('تاقیگە نموونەی وەرگرت', '${s['code'] ?? ''}', caseId: caseId);
  }

  static Future<void> submitResults({
    required String caseId,
    required Map<String, dynamic> s,
    required List<Map<String, dynamic>> rows,
    required String note,
    Uint8List? photo,
    required String labName,
  }) async {
    final critical = rows.any((r) => r['flag'] == 'HH' || r['flag'] == 'LL');
    await samples.doc(caseId).update({
      'status': results,
      'rows': rows,
      'note': note.trim(),
      if (photo != null) 'photo': Blob(photo),
      'critical': critical,
      'labName': labName,
      'resultsAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.notify(
      audience: 'managers',
      title: critical ? '🚨 ئەنجامی مەترسیداری تاقیگە' : '🔬 ئەنجامی تاقیگە گەیشت',
      body: '${s['code'] ?? ''}${critical ? ' — ${rows.where((r) => r['flag'] == 'HH' || r['flag'] == 'LL').map((r) => '${r['name']}: ${r['value']}').join('، ')}' : ''}',
      caseId: caseId,
    );
    await FirebaseService.activity(critical ? 'ئەنجامی مەترسیداری تاقیگە' : 'ناردنی ئەنجامی تاقیگە', '${s['code'] ?? ''}', caseId: caseId);
  }

  static Future<void> reject(String caseId, Map<String, dynamic> s, String reason, bool nurseFault, String labName) async {
    await samples.doc(caseId).update({
      'status': rejected,
      'rejectReason': reason.trim(),
      'nurseFault': nurseFault,
      'rejectedAt': FieldValue.serverTimestamp(),
      'labName': labName,
    });
    await FirebaseService.notify(
        audience: 'managers',
        title: '⚠️ نموونەی تاقیگە خراپ بوو',
        body: '${s['code'] ?? ''} — $reason${nurseFault ? ' (خەتای گەیاندنی پەرستار)' : ''}',
        caseId: caseId);
    await FirebaseService.activity('نموونەی خراپ', '${s['code'] ?? ''} — $reason', caseId: caseId);
  }

  // ---------------------------------------------------------------- بەڕێوەبەر
  // ناردنەوەی پەرستار بۆ هەمان نموونە: بێ پارە و بێ واسڵ
  static Future<void> sendRecollect(String caseId, Map<String, dynamic> c, Map<String, dynamic> s, UserAccount nurse) async {
    await FirebaseService.dispatchVisit(
      caseId: caseId,
      visitCount: (c['visitCount'] as num?)?.toInt() ?? 0,
      staff: nurse,
      staffRoleName: Catalog.nameOf(Catalog.staffRoles, nurse.staffRole, 'ku'),
      history: const [],
      patientName: (c['patientName'] ?? '').toString(),
    );
    final visitId = ((await FirebaseService.cases.doc(caseId).get()).data()?['currentVisitId'] ?? '').toString();
    if (visitId.isNotEmpty) await FirebaseService.visitsOf(caseId).doc(visitId).update({'recollect': true});
    await samples.doc(caseId).update({
      'status': recollect,
      'recollectUid': nurse.uid,
      'recollectCount': ((s['recollectCount'] as num?) ?? 0) + 1,
    });
    await FirebaseService.audit('ناردنەوەی پەرستار بۆ نموونە', '${s['code'] ?? ''} ← ${nurse.name}', targetId: caseId);
  }

  static Future<void> fineNurse(Map<String, dynamic> s, num amount, String reason) async {
    await AccountsService.addAdjustment((s['takenByUid'] ?? '').toString(), (s['takenByName'] ?? '').toString(),
        monthKey(DateTime.now()), -amount, reason.isEmpty ? 'تێکچوونی نموونەی ${s['code'] ?? ''}' : reason);
  }

  // یەک دوگمە: پەسەند و ناردن بۆ نەخۆش (و دکتۆری پەیوەست)
  static Future<void> approveAndRelease(String caseId, Map<String, dynamic> c, Map<String, dynamic> s, String patientNote) async {
    final rows = (s['rows'] as List?) ?? const [];
    final batch = _db.batch();
    batch.set(FirebaseService.labResultsOf(caseId), {
      'results': {for (final r in rows) if (r is Map) (r['name'] ?? '').toString(): '${r['value'] ?? ''} ${r['unit'] ?? ''}'.trim()},
      'rows': rows,
      'note': (s['note'] ?? '').toString(),
      'patientNote': patientNote.trim(),
      if (s['photo'] is Blob) 'photo': s['photo'],
      'code': s['code'] ?? '',
      'gender': s['gender'] ?? '',
      'enteredBy': FirebaseService.currentUid,
      'enteredAt': s['resultsAt'] ?? FieldValue.serverTimestamp(),
      'releasedAt': FieldValue.serverTimestamp(),
    });
    batch.update(FirebaseService.cases.doc(caseId), {
      'labStatus': LabStatus.released,
      'resultApprovedAt': FieldValue.serverTimestamp(),
      'releasedAt': FieldValue.serverTimestamp(),
      'labAbnormal': rows.any((r) => r is Map && (r['flag'] ?? '').toString().isNotEmpty),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(samples.doc(caseId), {'status': done, 'releasedAt': FieldValue.serverTimestamp()});
    await batch.commit();
    await FirebaseService.notify(recipientUid: (c['patientUid'] ?? '').toString(), title: 'lab_results_ready', body: '', caseId: caseId);
    final doctor = (c['careDoctorAccessUid'] ?? '').toString();
    if (doctor.isNotEmpty) {
      await FirebaseService.notify(recipientUid: doctor, title: '🔬 ئەنجامی تاقیگە', body: '${c['patientName'] ?? ''}', caseId: caseId);
    }
    await FirebaseService.audit('پەسەند و ناردنی ئەنجام بۆ نەخۆش', '${c['patientName'] ?? ''} (${s['code'] ?? ''})', targetId: caseId);
  }

  // ---------------------------------------------------------------- حیسابی تاقیگە
  static Future<num?> labPercent() async => (await AccountsService.rolePercents())[Catalog.roleLab];

  static Future<Timestamp?> lastPayoutAt() async {
    final q = await payouts.orderBy('upTo', descending: true).limit(1).get();
    return q.docs.isEmpty ? null : q.docs.first.data()['upTo'] as Timestamp?;
  }

  // ئەو فەحسانەی ئەنجامیان نێردراوە و هێشتا پارەی تاقیگە نەدراوە
  static Future<List<Map<String, dynamic>>> unpaid() async {
    final last = await lastPayoutAt();
    final q = await samples.where('status', whereIn: [results, done]).get();
    return q.docs
        .map((d) => {...d.data(), 'id': d.id})
        .where((s) {
          final t = s['resultsAt'];
          return t is Timestamp && (last == null || t.compareTo(last) > 0);
        })
        .toList()
      ..sort((a, b) => (b['resultsAt'] as Timestamp).compareTo(a['resultsAt'] as Timestamp));
  }

  static Future<void> payLab({required num base, required num percent, required int count}) async {
    final share = (base * percent / 100).round();
    await payouts.add({
      'base': base,
      'percent': percent,
      'share': share,
      'count': count,
      'month': monthKey(DateTime.now()),
      'upTo': FieldValue.serverTimestamp(),
    });
    try {
      final labs = await FirebaseService.users.where('staffRole', isEqualTo: Catalog.roleLab).get();
      for (final u in labs.docs) {
        await FirebaseService.notify(recipientUid: u.id, title: '💰 پارەی تاقیگە نێردرا', body: '$share د');
      }
    } catch (_) {}
    await FirebaseService.audit('ناردنی پارەی تاقیگە', '$count فەحس · کۆ $base · ٪$percent = $share د');
  }

  static Future<List<Map<String, dynamic>>> payoutHistory() async =>
      (await payouts.orderBy('upTo', descending: true).limit(24).get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();
}
