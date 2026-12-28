// care_service.dart
// فایلی چاودێری چالاک (بڕیاری خاوەن پڕۆژە 2026-12-27):
//   پەرستار دوای واسڵ: داخستنی فایل یان هێشتنەوە بە چالاکی (پلان: چارەسەری چەند ڕۆژە + کۆنێکت بە دکتۆری پسپۆڕ + تێبینی)
//   بەڕێوەبەر ڕەزامەندی دەدات ← فایل چالاک دەبێت، دکتۆرەکە دەتوانێت فایلەکە ببینێت
//   دکتۆر: گۆڕینی چارەسەر و داواکردنی فەحس ← ڕیکوێست بۆ بەڕێوەبەر
//   هەر ژەمێک کە ستاف دەیدات، بە کات و بەروار تۆمار دەکرێت (doses)

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'resident_service.dart';

class CareService {
  static const String roleSpecialist = 'role_specialist';
  static const int doctorHoursAfterClose = 12; // دکتۆری پسپۆڕ ١٢ کاتژمێر دوای داخستن فایلەکە دەبینێت

  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> _case(String id) => FirebaseService.cases.doc(id);
  static CollectionReference<Map<String, dynamic>> treatmentsOf(String caseId) => _case(caseId).collection('treatments');
  static CollectionReference<Map<String, dynamic>> dosesOf(String caseId) => _case(caseId).collection('doses');
  static CollectionReference<Map<String, dynamic>> labRequestsOf(String caseId) => _case(caseId).collection('labRequests');
  static CollectionReference<Map<String, dynamic>> photosOf(String caseId) => _case(caseId).collection('carePhotos');

  // ---------------------------------------------------------------- مێژووی نەخۆش (فایلە کۆنەکان)
  // patientAccess/{patientUid}: staff.{uid} = کاتی کردنەوە (Timestamp)، doctors.{uid} = true
  // ستافی سەردان لە کاتی سەرداندا و دکتۆری پەیوەستکراو هەموو فایلە کۆنەکانی ئەو نەخۆشە دەبینن.
  static DocumentReference<Map<String, dynamic>> accessOf(String patientUid) => _db.collection('patientAccess').doc(patientUid);

  static Future<void> grantStaffHistory(String patientUid, String staffUid, DateTime from) async {
    if (patientUid.isEmpty || staffUid.isEmpty) return;
    await accessOf(patientUid).set({'staff': {staffUid: Timestamp.fromDate(from)}}, SetOptions(merge: true));
  }

  static Future<void> revokeStaffHistory(String patientUid, String staffUid) async {
    if (patientUid.isEmpty || staffUid.isEmpty) return;
    try {
      await accessOf(patientUid).update({'staff.$staffUid': FieldValue.delete()});
    } catch (_) {}
  }

  static Future<void> grantDoctorHistory(String patientUid, String doctorUid) async {
    if (patientUid.isEmpty || doctorUid.isEmpty) return;
    await accessOf(patientUid).set({'doctors': {doctorUid: true}}, SetOptions(merge: true));
  }

  static Future<void> revokeDoctorHistory(String patientUid, String doctorUid) async {
    if (patientUid.isEmpty || doctorUid.isEmpty) return;
    try {
      await accessOf(patientUid).update({'doctors.$doctorUid': FieldValue.delete()});
    } catch (_) {}
  }

  // هەموو فایلەکانی نەخۆش (ستاف تەنها کاتێک دەیبینێت کە ڕێگەی هەبێت)
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamPatientHistory(String patientUid) =>
      FirebaseService.cases.where('patientUid', isEqualTo: patientUid).snapshots();

  // ---------------------------------------------------------------- کاتەکانی پلان
  // plan: {startDay: Timestamp (سەرەتای ڕۆژ), days: int, times: ['08:00', '20:00']}
  static List<DateTime> slotsOf(Map<String, dynamic>? plan) {
    if (plan == null) return const [];
    final start = plan['startDay'];
    final days = (plan['days'] as num?)?.toInt() ?? 0;
    final times = ((plan['times'] as List?) ?? const []).map((e) => e.toString()).toList();
    if (start is! Timestamp || days <= 0 || times.isEmpty) return const [];
    final s = start.toDate();
    final result = <DateTime>[];
    for (var d = 0; d < days; d++) {
      for (final t in times) {
        final p = t.split(':');
        final h = int.tryParse(p.first) ?? 0;
        final m = p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0;
        result.add(DateTime(s.year, s.month, s.day + d, h, m));
      }
    }
    result.sort();
    return result;
  }

  static String slotKey(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}T${two(d.hour)}:${two(d.minute)}';
  }

  // ئایا ئەمە دوایین سەردانی پلانەکەیە؟ (هیچ کاتێکی تر لە داهاتوودا نەماوە)
  static bool isLastVisitOfPlan(Map<String, dynamic> caseData) {
    if (caseData['activeCare'] != true) return true;
    final slots = slotsOf(caseData['carePlan'] is Map ? Map<String, dynamic>.from(caseData['carePlan'] as Map) : null);
    final now = DateTime.now().add(const Duration(minutes: 30));
    return !slots.any((s) => s.isAfter(now));
  }

  // ---------------------------------------------------------------- دکتۆرە پسپۆڕەکان (بۆ گەڕان بە ناو)
  // دکتۆری پسپۆڕ و دکتۆری خولاوە (بۆ پەیوەستکردن بە فایلی چالاک)
  static Future<List<Map<String, dynamic>>> specialists() async {
    final out = <Map<String, dynamic>>[];
    for (final role in [roleSpecialist, ResidentService.role]) {
      try {
        final snap = await FirebaseService.users
            .where('role', isEqualTo: 'staff')
            .where('staffRole', isEqualTo: role)
            .where('status', isEqualTo: 'approved')
            .get();
        out.addAll(snap.docs
            .where((d) => d.data()['blocked'] != true && d.data()['deleted'] != true)
            .map((d) => {
                  'uid': d.id,
                  'name': (d.data()['name'] ?? '').toString(),
                  'resident': role == ResidentService.role,
                }));
      } catch (_) {}
    }
    return out..sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));
  }

  // ---------------------------------------------------------------- وێنەی تێبینییەکان
  static Future<void> addPhotos(String caseId, List<Map<String, dynamic>> photos, {String byName = ''}) async {
    for (final p in photos) {
      final bytes = p['bytes'];
      if (bytes is! Uint8List) continue;
      await photosOf(caseId).add({
        'section': p['section'] ?? '',
        'image': Blob(bytes),
        'byUid': FirebaseService.currentUid ?? '',
        'byName': byName,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // ---------------------------------------------------------------- بەڕێوەبەر: ڕەزامەندی بۆ پلان
  static Future<void> approvePlan(String caseId, Map<String, dynamic> c) async {
    final plan = c['carePlan'] is Map ? Map<String, dynamic>.from(c['carePlan'] as Map) : <String, dynamic>{};
    final doctorUid = (plan['doctorUid'] ?? '').toString();
    final doctorName = (plan['doctorName'] ?? '').toString();
    final items = (plan['items'] as List?) ?? const [];
    final batch = _db.batch();
    batch.update(_case(caseId), {
      'activeCare': true,
      'followUpRequested': false,
      'carePlan': {...plan, 'status': 'approved', 'approvedAt': Timestamp.now()},
      if (doctorUid.isNotEmpty) 'careDoctorUid': doctorUid,
      if (doctorUid.isNotEmpty) 'careDoctorName': doctorName,
      if (doctorUid.isNotEmpty) 'careDoctorAccessUid': doctorUid,
      if (doctorUid.isNotEmpty) 'doctorUntil': FieldValue.delete(),
      'careClosedAt': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (items.isNotEmpty) {
      // چارەسەرە کۆنەکان دەگۆڕدرێن بە پلانی نوێ
      final old = await treatmentsOf(caseId).where('status', isEqualTo: 'approved').get();
      for (final d in old.docs) {
        batch.update(d.reference, {'status': 'replaced', 'replacedAt': FieldValue.serverTimestamp()});
      }
      batch.set(treatmentsOf(caseId).doc(), {
        'items': items,
        'kind': plan['kind'] ?? '',
        'note': plan['treatmentNote'] ?? '',
        'byUid': plan['byUid'] ?? '',
        'byName': plan['byName'] ?? '',
        'byRole': 'nurse',
        'status': 'approved',
        'createdAt': plan['createdAt'] ?? Timestamp.now(),
        'approvedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    final patientName = (c['patientName'] ?? '').toString();
    await FirebaseService.activity('ڕەزامەندی بۆ فایلی چالاک', '$patientName${doctorName.isNotEmpty ? ' · د. $doctorName' : ''}', caseId: caseId);
    if (doctorUid.isNotEmpty) {
      await grantDoctorHistory((c['patientUid'] ?? '').toString(), doctorUid);
      await FirebaseService.notify(
        recipientUid: (c['patientUid'] ?? '').toString(),
        title: 'دکتۆرێکی پسپۆڕ بە فایلەکەتەوە پەیوەست کرا',
        body: 'د. $doctorName',
        caseId: caseId,
      );
      await FirebaseService.notify(
        recipientUid: doctorUid,
        title: 'فایلی نەخۆشێک بە تۆوە پەیوەست کرا',
        body: '$patientName — دەتوانیت کردار و چارەسەرەکانی ببینیت',
        caseId: caseId,
      );
    }
    final staffUid = (plan['byUid'] ?? '').toString();
    if (staffUid.isNotEmpty) {
      await FirebaseService.notify(recipientUid: staffUid, title: 'پلانی چاودێری پەسەند کرا', body: patientName, caseId: caseId);
    }
  }

  // ---------------------------------------------------------------- چارەسەر (دکتۆر پێشنیار دەکات، بەڕێوەبەر پەسەندی دەکات)
  static Future<void> proposeTreatment({
    required String caseId,
    required String patientName,
    required List<Map<String, dynamic>> items,
    required String note,
    required String byName,
    Map<String, dynamic>? schedule, // {kind, times, days, startDay} — کاتەکانی ناردنی ستاف
  }) async {
    await treatmentsOf(caseId).add({
      'items': items,
      'note': note,
      if (schedule != null) 'schedule': schedule,
      'byUid': FirebaseService.currentUid ?? '',
      'byName': byName,
      'byRole': 'doctor',
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('پێشنیاری چارەسەری نوێ (دکتۆر)', '$patientName · $byName', caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: 'ڕیکوێستی چارەسەری نوێ لە دکتۆر', body: '$byName — $patientName', caseId: caseId);
  }

  static Future<void> decideTreatment(String caseId, String treatmentId, bool approve,
      {String patientName = '', String doctorUid = '', Map<String, dynamic>? treatment, Map<String, dynamic>? caseData}) async {
    final batch = _db.batch();
    // ئەگەر دکتۆر کاتی دیاری کردبێت: پلانی فایلەکە نوێ دەبێتەوە و کاتەکان دەچنە خشتەی بەڕێوەبەر
    final schedule = treatment?['schedule'];
    if (approve && schedule is Map) {
      final old = caseData?['carePlan'] is Map ? Map<String, dynamic>.from(caseData!['carePlan'] as Map) : <String, dynamic>{};
      batch.update(_case(caseId), {
        'activeCare': true,
        'carePlan': {
          ...old,
          ...Map<String, dynamic>.from(schedule),
          'useTreatment': true,
          'items': treatment?['items'] ?? const [],
          'status': 'approved',
          'approvedAt': Timestamp.now(),
          'byName': treatment?['byName'] ?? '',
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    if (approve) {
      final old = await treatmentsOf(caseId).where('status', isEqualTo: 'approved').get();
      for (final d in old.docs) {
        batch.update(d.reference, {'status': 'replaced', 'replacedAt': FieldValue.serverTimestamp()});
      }
    }
    batch.update(treatmentsOf(caseId).doc(treatmentId), {
      'status': approve ? 'approved' : 'rejected',
      'approvedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    await FirebaseService.activity(approve ? 'پەسەندکردنی چارەسەری دکتۆر' : 'ڕەتکردنەوەی چارەسەری دکتۆر', patientName, caseId: caseId);
    if (doctorUid.isNotEmpty) {
      await FirebaseService.notify(
        recipientUid: doctorUid,
        title: approve ? 'چارەسەرەکەت پەسەند کرا' : 'چارەسەرەکەت ڕەتکرایەوە',
        body: patientName,
        caseId: caseId,
      );
    }
  }

  // ستاف: ژەمێک درا (بە کات و بەروار)
  static Future<void> recordDose({
    required String caseId,
    required String visitId,
    required String treatmentId,
    required Map<String, dynamic> item,
    required String staffName,
  }) async {
    await dosesOf(caseId).add({
      'treatmentId': treatmentId,
      'visitId': visitId,
      'name': item['name'] ?? '',
      'dose': item['dose'] ?? '',
      'staffUid': FirebaseService.currentUid ?? '',
      'staffName': staffName,
      'givenAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------- فەحس (دکتۆر داوا دەکات)
  static Future<void> requestLab({
    required String caseId,
    required String patientName,
    required List<String> tests,
    required DateTime at,
    required String note,
    required String byName,
  }) async {
    await labRequestsOf(caseId).add({
      'tests': tests,
      'at': Timestamp.fromDate(at),
      'note': note,
      'byUid': FirebaseService.currentUid ?? '',
      'byName': byName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('داواکاری فەحس (دکتۆر)', '$patientName · ${tests.join('، ')}', caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: 'داواکاری فەحس لە دکتۆر', body: '$byName — $patientName', caseId: caseId);
  }

  // بەڕێوەبەر: پەسەندکردن ← فایلێکی تاقیگە بۆ نەخۆشەکە دروست دەکرێت (دواتر بۆ ستافی خەفەر دەینێریت)
  static Future<void> decideLab(String caseId, String requestId, Map<String, dynamic> req, Map<String, dynamic> c, bool approve) async {
    if (!approve) {
      await labRequestsOf(caseId).doc(requestId).update({'status': 'rejected', 'decidedAt': FieldValue.serverTimestamp()});
      await FirebaseService.activity('ڕەتکردنەوەی داواکاری فەحس', (c['patientName'] ?? '').toString(), caseId: caseId);
      return;
    }
    final tests = ((req['tests'] as List?) ?? const []).map((e) => e.toString()).toList();
    final at = req['at'] is Timestamp ? (req['at'] as Timestamp).toDate() : DateTime.now();
    final labRef = FirebaseService.cases.doc();
    final batch = _db.batch();
    batch.set(labRef, {
      'patientUid': c['patientUid'],
      'patientName': c['patientName'] ?? '',
      'phone': c['phone'] ?? '',
      'age': c['age'] ?? '',
      'gender': c['gender'] ?? '',
      'bloodGroup': c['bloodGroup'] ?? '',
      'chronicDiseases': c['chronicDiseases'] ?? const [],
      'address': c['address'] ?? '',
      'location': c['location'] ?? '',
      'type': 'lab',
      'service': '🧪 ${tests.join('، ')}',
      'services': tests,
      'labTests': tests,
      'labTestIds': const [],
      'labStatus': LabStatus.requested,
      'requestedDate': Timestamp.fromDate(DateTime(at.year, at.month, at.day)),
      'requestedHour': at.hour,
      'status': CaseStatus.newCase,
      'assignedStaffUid': '',
      'assignedStaffName': '',
      'currentVisitId': '',
      'labStaffUid': '',
      'visitCount': 0,
      'parentCaseId': caseId,
      'requestedByDoctor': req['byName'] ?? '',
      'careDoctorUid': req['byUid'] ?? '',
      'careDoctorName': req['byName'] ?? '',
      'careDoctorAccessUid': req['byUid'] ?? '',
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    batch.update(labRequestsOf(caseId).doc(requestId), {'status': 'approved', 'labCaseId': labRef.id, 'decidedAt': FieldValue.serverTimestamp()});
    await batch.commit();
    await FirebaseService.activity('پەسەندکردنی داواکاری فەحس', '${c['patientName'] ?? ''} · ${tests.join('، ')}', caseId: labRef.id);
  }

  // ---------------------------------------------------------------- ئاگادارکردنەوەی مەترسی (پێوانەکان)
  static CollectionReference<Map<String, dynamic>> alertsOf(String caseId) => _case(caseId).collection('careAlerts');

  static num? _n(dynamic v) => num.tryParse(AppStore.normalizeDigits((v ?? '').toString().trim()));

  // سنووری مەترسی: ئەگەر ژمارەیەک لەم سنوورانە دەرچێت ئاگادارکردنەوە دەنێردرێت
  static List<String> vitalDangers(Map vitals) {
    final out = <String>[];
    final bp = (vitals['bp'] ?? '').toString();
    final m = RegExp(r'(\d{2,3})\s*[/\\-]\s*(\d{2,3})').firstMatch(AppStore.normalizeDigits(bp));
    if (m != null) {
      final sys = int.parse(m.group(1)!), dia = int.parse(m.group(2)!);
      // بڕیاری خاوەن 2026-12-28: یەکێکیان بەسە
      if (sys >= 160 || dia >= 95) out.add('فشاری بەرز $bp');
      if (sys <= 85 || dia <= 45) out.add('فشاری نزم $bp');
    }
    final sugar = _n(vitals['sugar']);
    if (sugar != null && sugar > 0) {
      // تەنها بەرزی (سەرووی 235)؛ نزمی پەرستار خۆی چارەسەری دەکات
      if (sugar > 235) out.add('شەکری بەرز $sugar');
    }
    // لێدانی دڵ: 118 و سەرەوە، یان خوار 50
    final pulse = _n(vitals['pulse']);
    if (pulse != null && pulse > 0) {
      if (pulse >= 118) out.add('لێدانی دڵی بەرز $pulse');
      if (pulse < 50) out.add('لێدانی دڵی نزم $pulse');
    }
    // بڕیاری خاوەن: ئاگادارکردنەوە تەنها بۆ فشار، شەکر و لێدانی دڵ؛ ئەوانی تر تەنها بە سوور دەردەکەون
    return out;
  }

  // ژمارەی ناڕێک (بۆ پیشاندان بە سوور) — هەموو پێوانەکان
  static bool isAbnormal(String key, dynamic value) {
    final v = (value ?? '').toString().trim();
    if (v.isEmpty) return false;
    if (key == 'bp' || key == 'sugar' || key == 'pulse') return vitalDangers({key: v}).isNotEmpty;
    final n = _n(v);
    if (n == null || n <= 0) return false;
    switch (key) {
      case 'spo2':
        return n < 92;
      case 'resp':
        return n > 28 || n < 10;
      case 'temp':
        return n >= 39 || n <= 35;
    }
    return false;
  }

  static Future<void> raiseAlert({
    required String caseId,
    required Map<String, dynamic> c,
    required String visitId,
    required List<String> dangers,
    required String staffName,
    String staffPhone = '',
    Map<String, dynamic>? vitals,
  }) async {
    final text = dangers.join(' · ');
    await alertsOf(caseId).add({
      'visitId': visitId,
      'text': text,
      'byUid': FirebaseService.currentUid ?? '',
      'byName': staffName,
      'at': FieldValue.serverTimestamp(),
    });
    try {
      await _case(caseId).update({'lastAlertAt': FieldValue.serverTimestamp(), 'lastAlertText': text});
    } catch (_) {}
    final patient = (c['patientName'] ?? '').toString();
    await FirebaseService.notify(audience: 'managers', title: '🚨 پێوانەی مەترسیدار', body: '$patient — $text ($staffName)', caseId: caseId);
    final doctorUid = (c['careDoctorAccessUid'] ?? '').toString();
    if (doctorUid.isNotEmpty) {
      await FirebaseService.notify(recipientUid: doctorUid, title: '🚨 پێوانەی مەترسیدار', body: '$patient — $text ($staffName)', caseId: caseId);
    } else {
      // بێ دکتۆری پسپۆڕ ← دکتۆری خولاوەی ئەکتیڤ
      try {
        if (await ResidentService.anyResident()) await ResidentService.ask(caseId: caseId, c: c, text: text, byName: staffName, byPhone: staffPhone, kind: 'alert', vitals: vitals);
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------- پرسیاری پەرستار بۆ دکتۆر
  static CollectionReference<Map<String, dynamic>> questionsOf(String caseId) => _case(caseId).collection('careQuestions');

  static Future<void> askQuestion({
    required String caseId,
    required Map<String, dynamic> c,
    required String text,
    required List<Uint8List> photos,
    required String byName,
  }) async {
    await questionsOf(caseId).add({
      'text': text,
      'photos': photos.take(3).map((p) => Blob(p)).toList(),
      'byUid': FirebaseService.currentUid ?? '',
      'byName': byName,
      'at': FieldValue.serverTimestamp(),
      'answer': '',
    });
    final doctorUid = (c['careDoctorAccessUid'] ?? '').toString();
    if (doctorUid.isNotEmpty) {
      await FirebaseService.notify(recipientUid: doctorUid, title: 'پرسیارێکی نوێ لە پەرستارەوە', body: '${c['patientName'] ?? ''} — $byName', caseId: caseId);
    }
    await FirebaseService.activity('پرسیار بۆ دکتۆر', '${c['patientName'] ?? ''}', caseId: caseId);
  }

  static Future<void> answerQuestion({
    required String caseId,
    required String questionId,
    required Map<String, dynamic> q,
    required String answer,
    required String byName,
    String patientName = '',
  }) async {
    await questionsOf(caseId).doc(questionId).update({
      'answer': answer,
      'answerBy': byName,
      'answerByUid': FirebaseService.currentUid ?? '',
      'answeredAt': FieldValue.serverTimestamp(),
    });
    final asker = (q['byUid'] ?? '').toString();
    if (asker.isNotEmpty) {
      await FirebaseService.notify(recipientUid: asker, title: 'د. $byName وەڵامی پرسیارەکەتی دایەوە', body: patientName, caseId: caseId);
    }
  }

  // ---------------------------------------------------------------- ڕەچەتەی فەرمی دکتۆر (← بەڕێوەبەر ← نەخۆش)
  static CollectionReference<Map<String, dynamic>> prescriptionsOf(String caseId) => _case(caseId).collection('prescriptions');

  static String prescriptionText(Map<String, dynamic> p) {
    final b = StringBuffer('ڕەچەتەی د. ${p['byName'] ?? ''}\n');
    for (final m in (p['items'] as List?) ?? const []) {
      if (m is! Map) continue;
      b.write('• ${m['name'] ?? ''}');
      if ((m['dose'] ?? '').toString().isNotEmpty) b.write(' — ${m['dose']}');
      if ((m['perDay'] ?? '').toString().isNotEmpty) b.write(' — ${m['perDay']} جار لە ڕۆژێکدا');
      if ((m['days'] ?? '').toString().isNotEmpty) b.write(' — بۆ ${m['days']} ڕۆژ');
      b.write('\n');
    }
    if ((p['note'] ?? '').toString().isNotEmpty) b.write('📝 ${p['note']}');
    return b.toString().trim();
  }

  static Future<void> proposePrescription({
    required String caseId,
    required Map<String, dynamic> c,
    required List<Map<String, dynamic>> items,
    required String note,
    required String byName,
  }) async {
    await prescriptionsOf(caseId).add({
      'items': items,
      'note': note,
      'byUid': FirebaseService.currentUid ?? '',
      'byName': byName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('ڕەچەتەی دکتۆر (داواکاری)', '${c['patientName'] ?? ''} · د. $byName', caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: 'ڕەچەتەیەکی نوێ چاوەڕێی ڕەزامەندی تۆیە', body: '${c['patientName'] ?? ''} · د. $byName', caseId: caseId);
  }

  static Future<void> decidePrescription(String caseId, String id, Map<String, dynamic> p, Map<String, dynamic> c, bool approve) async {
    String fileId = '';
    if (approve) {
      final patientUid = (c['patientUid'] ?? '').toString();
      final ref = await FirebaseService.files.add({
        'patientUid': patientUid,
        'kind': 'prescription',
        'patientName': c['patientName'] ?? '',
        'phone': c['phone'] ?? '',
        'note': prescriptionText(p),
        'items': p['items'] ?? const [], // بۆ «دەرمانەکانی ئەمڕۆ» لای نەخۆش
        'fromDoctor': p['byName'] ?? '',
        'caseId': caseId,
        'hiddenByPatient': false,
        'createdAt': FieldValue.serverTimestamp(),
        'retainUntil': AppStore.retainUntilFromNow(),
      });
      fileId = ref.id;
      await FirebaseService.notify(recipientUid: patientUid, title: 'ڕەچەتەیەکی نوێ لە د. ${p['byName'] ?? ''}', body: 'لە پڕۆفایل ← ڕەچەتە و فەحسەکانی خۆم', caseId: caseId);
    }
    await prescriptionsOf(caseId).doc(id).update({
      'status': approve ? 'approved' : 'rejected',
      if (fileId.isNotEmpty) 'fileId': fileId,
      'decidedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.notify(
      recipientUid: (p['byUid'] ?? '').toString(),
      title: approve ? 'ڕەچەتەکەت پەسەند کرا و نێردرا بۆ نەخۆش' : 'ڕەچەتەکەت ڕەتکرایەوە',
      body: '${c['patientName'] ?? ''}',
      caseId: caseId,
    );
  }

  // ---------------------------------------------------------------- پوختەی کۆتایی دکتۆر
  // دکتۆر (ئارەزوومەندانە) ← چاوەڕێی ڕەزامەندی بەڕێوەبەر
  static Future<void> saveDoctorSummary(String caseId, Map<String, dynamic> c, String text, String byName) async {
    await _case(caseId).update({
      'doctorSummaryDraft': text,
      'doctorSummaryDraftBy': byName,
      'doctorSummaryDraftAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('پوختەی کۆتایی دکتۆر (داواکاری)', '${c['patientName'] ?? ''} · د. $byName', caseId: caseId);
    await FirebaseService.notify(audience: 'managers', title: 'پوختەی کۆتایی دکتۆر چاوەڕێی ڕەزامەندی تۆیە', body: '${c['patientName'] ?? ''} · د. $byName', caseId: caseId);
  }

  static Future<void> decideDoctorSummary(String caseId, Map<String, dynamic> c, bool approve) async {
    await _case(caseId).update({
      if (approve) ...{
        'doctorSummary': c['doctorSummaryDraft'] ?? '',
        'doctorSummaryBy': c['doctorSummaryDraftBy'] ?? '',
        'doctorSummaryAt': FieldValue.serverTimestamp(),
      },
      'doctorSummaryDraft': FieldValue.delete(),
      'doctorSummaryDraftBy': FieldValue.delete(),
      'doctorSummaryDraftAt': FieldValue.delete(),
    });
    final doctorUid = (c['careDoctorAccessUid'] ?? c['careDoctorUid'] ?? '').toString();
    if (doctorUid.isNotEmpty) {
      await FirebaseService.notify(
        recipientUid: doctorUid,
        title: approve ? 'پوختەکەت پەسەند کرا' : 'پوختەکەت ڕەتکرایەوە',
        body: '${c['patientName'] ?? ''}',
        caseId: caseId,
      );
    }
  }

  // ---------------------------------------------------------------- دکتۆر نەخۆش زیاد دەکات (بە ژمارەی مۆبایل)
  static CollectionReference<Map<String, dynamic>> get doctorLinks => _db.collection('doctorLinks');

  static Future<void> requestPatientLink({required String phone, required String note, required String doctorName}) async {
    final p = AppStore.canonicalPhone(phone);
    await doctorLinks.add({
      'doctorUid': FirebaseService.currentUid ?? '',
      'doctorName': doctorName,
      'phone': p,
      'note': note,
      'status': 'requested',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('داواکاری زیادکردنی نەخۆش (دکتۆر)', '$doctorName ← $p');
    await FirebaseService.notify(audience: 'managers', title: 'دکتۆر داوای زیادکردنی نەخۆشی کرد', body: 'د. $doctorName — $p');
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyLinks(String doctorUid) =>
      doctorLinks.where('doctorUid', isEqualTo: doctorUid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamPendingLinks() =>
      doctorLinks.where('status', isEqualTo: 'requested').snapshots();

  static Future<Map<String, dynamic>?> findPatientByPhone(String phone) async {
    final snap = await FirebaseService.users.where('phone', isEqualTo: AppStore.canonicalPhone(phone)).get();
    for (final d in snap.docs) {
      if (d.data()['role'] == 'patient' && d.data()['deleted'] != true) return {'uid': d.id, ...d.data()};
    }
    return null;
  }

  // بەڕێوەبەر: ڕەزامەندی ← فایلێکی «چاودێری دکتۆر» بۆ نەخۆشەکە دروست دەکرێت
  static Future<void> approveLink(String linkId, Map<String, dynamic> link, Map<String, dynamic> patient) async {
    final doctorUid = (link['doctorUid'] ?? '').toString();
    final doctorName = (link['doctorName'] ?? '').toString();
    final patientUid = (patient['uid'] ?? '').toString();
    final ref = FirebaseService.cases.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'patientUid': patientUid,
      'patientName': patient['name'] ?? '',
      'phone': patient['phone'] ?? '',
      'age': patient['age'] ?? '',
      'gender': patient['gender'] ?? '',
      'bloodGroup': patient['bloodGroup'] ?? '',
      'chronicDiseases': patient['chronicDiseases'] ?? const [],
      'address': patient['address'] ?? '',
      'location': patient['address'] ?? '',
      'type': 'doctor',
      'service': '🩺 چاودێری د. $doctorName',
      'services': ['چاودێری د. $doctorName'],
      'status': CaseStatus.followUp,
      'assignedStaffUid': '',
      'assignedStaffName': '',
      'currentVisitId': '',
      'labStaffUid': '',
      'visitCount': 0,
      'activeCare': true,
      'carePlan': {
        'status': 'approved',
        'useDoctor': true,
        'doctorUid': doctorUid,
        'doctorName': doctorName,
        'doctorNote': link['note'] ?? '',
        'byUid': doctorUid,
        'byName': doctorName,
        'createdAt': Timestamp.now(),
        'approvedAt': Timestamp.now(),
      },
      'careDoctorUid': doctorUid,
      'careDoctorName': doctorName,
      'careDoctorAccessUid': doctorUid,
      'doctorLinkId': linkId,
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    batch.update(doctorLinks.doc(linkId), {
      'status': 'approved',
      'patientUid': patientUid,
      'patientName': patient['name'] ?? '',
      'caseId': ref.id,
      'decidedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    await grantDoctorHistory(patientUid, doctorUid);
    await FirebaseService.activity('پەیوەستکردنی نەخۆش بە دکتۆر', '${patient['name'] ?? ''} · د. $doctorName', caseId: ref.id);
    await FirebaseService.notify(recipientUid: doctorUid, title: 'نەخۆشەکە پەیوەست کرا', body: '${patient['name'] ?? ''}', caseId: ref.id);
    await FirebaseService.notify(recipientUid: patientUid, title: 'دکتۆرێکی پسپۆڕ بە فایلەکەتەوە پەیوەست کرا', body: 'د. $doctorName', caseId: ref.id);
  }

  static Future<void> rejectLink(String linkId, Map<String, dynamic> link, {String reason = ''}) async {
    await doctorLinks.doc(linkId).update({'status': 'rejected', 'reason': reason, 'decidedAt': FieldValue.serverTimestamp()});
    await FirebaseService.notify(
      recipientUid: (link['doctorUid'] ?? '').toString(),
      title: 'داواکاری زیادکردنی نەخۆش ڕەتکرایەوە',
      body: '${link['phone'] ?? ''}${reason.isNotEmpty ? ' — $reason' : ''}',
    );
  }

  // نەخۆش: ئەو دکتۆرانەی ئێستا فایلەکەی دەبینن
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyDoctorsAsPatient(String patientUid) =>
      FirebaseService.cases.where('patientUid', isEqualTo: patientUid).snapshots();

  // ---------------------------------------------------------------- خشتەی ڕۆژانە
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamActiveCare() =>
      FirebaseService.cases.where('activeCare', isEqualTo: true).snapshots();

  // ئەو کاتانەی ئەمڕۆ و سبەی هێشتا ستافیان بۆ نەنێردراوە
  static List<DateTime> pendingSlots(Map<String, dynamic> c, {int daysAhead = 1}) {
    final plan = c['carePlan'] is Map ? Map<String, dynamic>.from(c['carePlan'] as Map) : null;
    if (plan == null || plan['status'] != 'approved') return const [];
    final done = ((c['careDispatched'] as List?) ?? const []).map((e) => e.toString()).toSet();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(Duration(days: daysAhead + 1));
    return slotsOf(plan)
        .where((s) => s.isAfter(now.subtract(const Duration(hours: 1))) && s.isBefore(limit) && !done.contains(slotKey(s)))
        .toList();
  }

  // ---------------------------------------------------------------- دکتۆر: فایلە پەیوەستەکان
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamDoctorCases(String uid) =>
      FirebaseService.cases.where('careDoctorAccessUid', isEqualTo: uid).snapshots();

  // دوای ١٢ کاتژمێر لە داخستن: دەسەڵاتی دکتۆر لادەبرێت (لەلایەن دکتۆر یان بەڕێوەبەرەوە)
  static Future<void> endDoctorAccessIfExpired(String caseId, Map<String, dynamic> c) async {
    final until = c['doctorUntil'];
    if (until is! Timestamp || DateTime.now().isBefore(until.toDate())) return;
    if ((c['careDoctorAccessUid'] ?? '').toString().isEmpty) return;
    try {
      await _case(caseId).update({'careDoctorAccessUid': ''});
    } catch (_) {}
    await revokeDoctorHistory((c['patientUid'] ?? '').toString(), (c['careDoctorAccessUid'] ?? '').toString());
  }

  // بەڕێوەبەر: فایلی چالاکی داخراو دەچێتە ئەرشیف (دوای ١٢ کاتژمێر ئەگەر دکتۆری لەسەر بوو)
  static Future<void> archiveClosedCareIfDue(String caseId, Map<String, dynamic> c) async {
    if (c['careClosedAt'] == null || c['archived'] == true) return;
    final until = c['doctorUntil'];
    if (until is Timestamp && DateTime.now().isBefore(until.toDate())) return;
    try {
      await _case(caseId).update({'archived': true, 'archivedAt': FieldValue.serverTimestamp(), 'careDoctorAccessUid': ''});
    } catch (_) {}
    await revokeDoctorHistory((c['patientUid'] ?? '').toString(), (c['careDoctorAccessUid'] ?? '').toString());
  }

  // بەڕێوەبەر: کۆتاییهێنان بە پەیوەندی دکتۆر (دکتۆر ١٢ کاتژمێری تر دەیبینێت)
  static Future<void> endDoctorLink(String caseId, Map<String, dynamic> c) async {
    final until = Timestamp.fromDate(DateTime.now().add(const Duration(hours: doctorHoursAfterClose)));
    await _case(caseId).update({
      'doctorUntil': until,
      if (c['type'] == 'doctor') ...{
        'status': CaseStatus.closed,
        'activeCare': false,
        'careClosedAt': FieldValue.serverTimestamp(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity('کۆتاییهێنان بە پەیوەندی دکتۆر', '${c['patientName'] ?? ''} · د. ${c['careDoctorName'] ?? ''}', caseId: caseId);
    final doctorUid = (c['careDoctorAccessUid'] ?? '').toString();
    if (doctorUid.isNotEmpty) {
      await FirebaseService.notify(
        recipientUid: doctorUid,
        title: 'پەیوەندی فایلێک کۆتایی هات',
        body: '${c['patientName'] ?? ''} — $doctorHoursAfterClose کاتژمێری تر دەیبینیت',
        caseId: caseId,
      );
    }
  }

  // بەڕێوەبەر: دوای doctorUntil دەسەڵاتی دکتۆر لادەبرێت (بۆ هەموو فایلەکان)
  static Future<void> sweepDoctorAccess(String caseId, Map<String, dynamic> c) async {
    final until = c['doctorUntil'];
    if (until is! Timestamp || DateTime.now().isBefore(until.toDate())) return;
    if ((c['careDoctorAccessUid'] ?? '').toString().isEmpty) return;
    await endDoctorAccessIfExpired(caseId, c);
  }
}
