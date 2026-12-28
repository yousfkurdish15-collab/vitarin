// resident_service.dart
// دکتۆری نیشتەجێی خولاوە (بڕیاری خاوەن پڕۆژە ٢٠٢٦-١٢-٢٨):
//   • لای ستاف ئامادەیە؛ لای نەخۆش شاراوەیە تا بەڕێوەبەر appSettings/main.residentForPatients دەکاتەوە
//   • ئەگەر فایل دکتۆری پسپۆڕی نەبوو: پەرستار پرسیار لە دکتۆری ئەکتیڤ دەکات (residentQuestions)،
//     ژمارەی دکتۆری ئەکتیڤ دەبینێت، و دەتوانێت داوای سەردانی دکتۆر بکات (بە ڕەزامەندی بەڕێوەبەر/ئادمین)
//   • ئاگاداری مەترسی (فشار، شەکر، لێدان) بۆ دکتۆری ئەکتیڤ دەچێت ئەگەر دکتۆری پسپۆڕ نەبوو

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'app_store.dart';
import 'care_service.dart';
import 'contact_service.dart';
import 'firebase_service.dart';

class ResidentService {
  static const String role = 'role_resident';
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get questions => _db.collection('residentQuestions');
  static DocumentReference<Map<String, dynamic>> get settingsDoc => _db.collection('appSettings').doc('main');

  // ---------------------------------------------------------------- پیشاندان بۆ نەخۆش (شاراوە تا بەڕێوەبەر دەیکاتەوە)
  static final ValueNotifier<bool> forPatients = ValueNotifier(false);
  static bool _listening = false;
  static void listenFlag() {
    if (_listening) return;
    _listening = true;
    settingsDoc.snapshots().listen((d) => forPatients.value = d.data()?['residentForPatients'] == true, onError: (_) {});
  }

  static Future<void> setForPatients(bool on) async {
    await settingsDoc.set({'residentForPatients': on}, SetOptions(merge: true));
    await FirebaseService.audit(on ? 'دکتۆری خولاوە بۆ نەخۆش دەرکەوت' : 'دکتۆری خولاوە لای نەخۆش شاردرایەوە', '');
  }

  // ---------------------------------------------------------------- دکتۆرە ئەکتیڤەکان (ژمارەی مۆبایل بۆ پەرستار)
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamDuty() => ContactService.onDuty.where('staffRole', isEqualTo: role).snapshots();

  static List<Map<String, String>> activeFrom(QuerySnapshot<Map<String, dynamic>>? q) => [
        for (final d in q?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
          if (ContactService.isDutyActive(d.data()))
            {'uid': d.id, 'name': (d.data()['name'] ?? '').toString(), 'phone': (d.data()['phone'] ?? '').toString()},
      ];

  static Future<List<Map<String, String>>> activeResidents() async {
    try {
      return activeFrom(await streamDuty().first);
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------- پرسیار / ئاگاداری بۆ دکتۆری خەفەر
  static Future<void> ask({
    required String caseId,
    required Map<String, dynamic> c,
    required String text,
    List<Uint8List> photos = const [],
    required String byName,
    String byPhone = '',
    String kind = 'question', // question یان alert
    Map<String, dynamic>? vitals,
  }) async {
    await questions.add({
      'caseId': caseId,
      'kind': kind,
      'patientName': c['patientName'] ?? '',
      'age': (c['age'] ?? '').toString(),
      'chronicDiseases': c['chronicDiseases'] ?? const [],
      if (c['allergies'] is Map) 'allergies': c['allergies'],
      if (vitals != null) 'vitals': vitals,
      'text': text,
      'photos': photos.take(3).map((p) => Blob(p)).toList(),
      'byUid': FirebaseService.currentUid ?? '',
      'byName': byName,
      'byPhone': byPhone,
      'answer': '',
      'at': FieldValue.serverTimestamp(),
    });
    final title = kind == 'alert' ? '🚨 پێوانەی مەترسیدار' : '💬 پرسیاری پەرستار';
    for (final r in await activeResidents()) {
      await FirebaseService.notify(recipientUid: r['uid']!, title: title, body: '${c['patientName'] ?? ''} — $text ($byName)', caseId: caseId);
    }
    await FirebaseService.activity(kind == 'alert' ? 'ئاگاداری مەترسی بۆ دکتۆری خەفەر' : 'پرسیار لە دکتۆری خەفەر', '${c['patientName'] ?? ''}: $text', caseId: caseId);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAll() => questions.orderBy('at', descending: true).limit(100).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMine(String caseId, String uid) =>
      questions.where('byUid', isEqualTo: uid).where('caseId', isEqualTo: caseId).snapshots();

  static Future<void> answer(String id, Map<String, dynamic> q, String text, String byName) async {
    await questions.doc(id).update({
      'answer': text.trim(),
      'answerBy': byName,
      'answerByUid': FirebaseService.currentUid ?? '',
      'answeredAt': FieldValue.serverTimestamp(),
    });
    final asker = (q['byUid'] ?? '').toString();
    if (asker.isNotEmpty) {
      await FirebaseService.notify(recipientUid: asker, title: '🩺 وەڵامی دکتۆر', body: '${q['patientName'] ?? ''} — د. $byName', caseId: (q['caseId'] ?? '').toString());
    }
    await FirebaseService.activity('وەڵامی دکتۆری خەفەر', '${q['patientName'] ?? ''}', caseId: (q['caseId'] ?? '').toString());
  }

  // ---------------------------------------------------------------- داواکاری سەردانی دکتۆر (لەلایەن پەرستارەوە)
  static Future<void> requestVisit(String caseId, Map<String, dynamic> c, String note, String byName) async {
    await FirebaseService.cases.doc(caseId).update({
      'residentRequest': {
        'status': 'requested',
        'note': note.trim(),
        'byName': byName,
        'byUid': FirebaseService.currentUid ?? '',
        'at': Timestamp.now(),
      },
    });
    await FirebaseService.notify(audience: 'managers', title: '🩺 داواکاری دکتۆری خولاوە', body: '${c['patientName'] ?? ''} — $byName: $note', caseId: caseId);
    await FirebaseService.activity('داواکاری دکتۆری خولاوە', '${c['patientName'] ?? ''}: $note', caseId: caseId);
  }

  // بەڕێوەبەر/ئادمین: ڕەزامەندی ← فایلێکی نوێ بۆ هەمان نەخۆش، بۆ ناردنی دکتۆر
  static Future<String> approveVisit(String caseId, Map<String, dynamic> c) async {
    final req = c['residentRequest'] is Map ? Map<String, dynamic>.from(c['residentRequest'] as Map) : <String, dynamic>{};
    final ref = await FirebaseService.cases.add({
      for (final k in ['patientUid', 'patientName', 'subjectKey', 'relation', 'accountName', 'phone', 'age', 'gender',
        'bloodGroup', 'chronicDiseases', 'allergies', 'address', 'location'])
        if (c[k] != null) k: c[k],
      'type': 'treatment',
      'service': '🩺 سەردانی دکتۆری خولاوە',
      'services': ['سەردانی دکتۆری خولاوە'],
      'serviceIds': <String>[],
      'residentVisit': true,
      'parentCaseId': caseId,
      'requestNote': (req['note'] ?? '').toString(),
      'status': 'new',
      'assignedStaffUid': '',
      'assignedStaffName': '',
      'currentVisitId': '',
      'labStaffUid': '',
      'visitCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    await FirebaseService.cases.doc(caseId).update({
      'residentRequest.status': 'approved',
      'residentRequest.newCaseId': ref.id,
    });
    await FirebaseService.audit('ڕەزامەندی داواکاری دکتۆری خولاوە', '${c['patientName'] ?? ''}', targetId: ref.id);
    return ref.id;
  }

  static Future<void> rejectVisit(String caseId, Map<String, dynamic> c) async {
    await FirebaseService.cases.doc(caseId).update({'residentRequest.status': 'rejected'});
    final by = c['residentRequest'] is Map ? ((c['residentRequest'] as Map)['byUid'] ?? '').toString() : '';
    if (by.isNotEmpty) {
      await FirebaseService.notify(recipientUid: by, title: 'داواکاری دکتۆر ڕەتکرایەوە', body: '${c['patientName'] ?? ''}', caseId: caseId);
    }
    await FirebaseService.audit('ڕەتکردنەوەی داواکاری دکتۆری خولاوە', '${c['patientName'] ?? ''}', targetId: caseId);
  }

  // ---------------------------------------------------------------- بەڕێوەبەر: دکتۆری خولاوە لە جیاتی دکتۆری پسپۆڕ
  static Future<List<Map<String, String>>> approvedResidents() async {
    final q = await FirebaseService.users.where('role', isEqualTo: 'staff').where('staffRole', isEqualTo: role).get();
    return [
      for (final d in q.docs)
        if (d.data()['status'] == 'approved' && d.data()['blocked'] != true && d.data()['deleted'] != true && d.data()['archived'] != true)
          {'uid': d.id, 'name': (d.data()['name'] ?? '').toString()},
    ];
  }

  // جارێ ناچالاکە (خاوەن پڕۆژە ٢٠٢٦-١٢-٢٨): تا بەڕێوەبەر دکتۆری خولاوە پەسەند نەکات، هیچ شتێک بۆ پەرستار دەرناکەوێت
  static Future<bool>? _any;
  static Future<bool> anyResident() => _any ??= approvedResidents().then((l) => l.isNotEmpty).catchError((_) {
        _any = null;
        return false;
      });

  static Future<void> linkToCase(String caseId, Map<String, dynamic> c, Map<String, String> r) async {
    await FirebaseService.cases.doc(caseId).update({
      'careDoctorAccessUid': r['uid'],
      'careDoctorName': r['name'],
      'careDoctorRole': role,
    });
    await CareService.grantDoctorHistory((c['patientUid'] ?? '').toString(), r['uid']!);
    await FirebaseService.notify(recipientUid: r['uid']!, title: 'فایلێکی نوێ بۆ تۆ', body: '${c['patientName'] ?? ''}', caseId: caseId);
    await FirebaseService.audit('پەیوەستکردنی دکتۆری خولاوە', '${c['patientName'] ?? ''} ← ${r['name']}', targetId: caseId);
  }

  // دکتۆری خولاوە: ناردنی نەخۆش بۆ نەخۆشخانە
  static Future<void> referToHospital(String caseId, String visitId, Map<String, dynamic> c, String byName) async {
    await FirebaseService.visitsOf(caseId).doc(visitId).update({'hospitalReferral': true, 'hospitalReferralAt': FieldValue.serverTimestamp()});
    await FirebaseService.notify(audience: 'managers', title: '🏥 ناردن بۆ نەخۆشخانە', body: '${c['patientName'] ?? ''} — د. $byName', caseId: caseId);
    await FirebaseService.activity('ناردن بۆ نەخۆشخانە', '${c['patientName'] ?? ''} — د. $byName', caseId: caseId);
  }
}
