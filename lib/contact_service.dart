// contact_service.dart
// پەیوەندی نەخۆش بە بەڕێوەبەرەوە (ڕەخنە و چات)، فریاکەوتنی خێرا، و لیستی ستافی خەفەر.
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_store.dart';
import 'firebase_service.dart';

class ContactService {
  static final _db = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get conversations => _db.collection('conversations');
  static CollectionReference<Map<String, dynamic>> messagesOf(String id) => conversations.doc(id).collection('messages');
  static CollectionReference<Map<String, dynamic>> get emergencies => _db.collection('emergencies');
  static CollectionReference<Map<String, dynamic>> get onDuty => _db.collection('onDuty');

  static const String typeChat = 'chat';
  static const String typeComplaint = 'complaint';

  // ---------------------------------------------------------------- ڕەخنە و چات
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamPatientConversations(String uid) =>
      conversations.where('patientUid', isEqualTo: uid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamManagerConversations(String type) =>
      conversations.where('type', isEqualTo: type).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamManagerUnread() =>
      conversations.where('unreadManager', isEqualTo: true).snapshots();

  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamConversation(String id) => conversations.doc(id).snapshots();

  // بەڕێوەبەر: سڕینەوەی گفتوگۆ لەگەڵ هەموو نامەکانی
  static Future<void> deleteConversation(String id, String patientName) async {
    final q = await messagesOf(id).get();
    for (final m in q.docs) {
      await m.reference.delete();
    }
    await conversations.doc(id).delete();
    await FirebaseService.audit('سڕینەوەی گفتوگۆ', patientName, targetId: id);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMessages(String id) =>
      messagesOf(id).orderBy('createdAt').snapshots();

  static String _preview(String text, Uint8List? image, Uint8List? audio) {
    if (text.trim().isNotEmpty) return text.trim().length > 80 ? '${text.trim().substring(0, 80)}…' : text.trim();
    if (image != null) return '📷';
    if (audio != null) return '🎤';
    return '';
  }

  // نەخۆش: دەستپێکردنی ڕەخنە یان چاتی نوێ لەگەڵ یەکەم نامە
  static Future<String> startConversation(UserAccount patient, String type,
      {String text = '', Uint8List? image, Uint8List? audio, String audioMime = ''}) async {
    final ref = conversations.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'type': type,
      'patientUid': patient.uid,
      'patientName': patient.name,
      'patientPhone': patient.phone,
      'status': 'open',
      'lastText': _preview(text, image, audio),
      'lastAt': FieldValue.serverTimestamp(),
      'unreadManager': true,
      'unreadPatient': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(ref.collection('messages').doc(), _message(patient.uid, false, text, image, audio, audioMime));
    await batch.commit();
    await FirebaseService.notify(
      audience: 'managers',
      title: type == typeChat ? '💬 چاتی نوێ: ${patient.name}' : '📝 ڕەخنە/گلەیی نوێ: ${patient.name}',
      body: _openHint,
    );
    await FirebaseService.activity(type == typeChat ? 'دەستپێکردنی چات لەگەڵ بەڕێوەبەر' : 'ناردنی ڕەخنە/گلەیی', patient.name);
    return ref.id;
  }

  static Map<String, dynamic> _message(String uid, bool fromManager, String text, Uint8List? image, Uint8List? audio, String audioMime) => {
        'senderUid': uid,
        'fromManager': fromManager,
        'text': text.trim(),
        if (image != null) 'image': Blob(image),
        if (audio != null) 'audio': Blob(audio),
        if (audio != null) 'audioMime': audioMime,
        'createdAt': FieldValue.serverTimestamp(),
      };

  static Future<void> sendMessage(String convId, Map<String, dynamic> conv,
      {required bool fromManager, String text = '', Uint8List? image, Uint8List? audio, String audioMime = ''}) async {
    final uid = FirebaseService.currentUid ?? '';
    final batch = _db.batch();
    batch.set(messagesOf(convId).doc(), _message(uid, fromManager, text, image, audio, audioMime));
    batch.update(conversations.doc(convId), {
      'lastText': _preview(text, image, audio),
      'lastAt': FieldValue.serverTimestamp(),
      if (fromManager) 'unreadPatient': true else 'unreadManager': true,
    });
    await batch.commit();
    if (fromManager) {
      await FirebaseService.notify(
        recipientUid: (conv['patientUid'] ?? '').toString(),
        title: conv['type'] == typeChat ? '💬 وەڵامی بەڕێوەبەر' : '📝 وەڵامی ڕەخنەکەت',
        body: _openHint,
      );
    }
  }

  // دەقی نامە لە ئاگادارکردنەوەکاندا نانووسرێت، بۆ ئەوەی دوای سڕینەوە یان ڕاستکردنەوە لەوێ نەمێنێت
  static const String _openHint = 'نامەکە لە بەشی چاتدا ببینە';

  // خاوەنی نامە دەقەکەی ڕاست دەکاتەوە
  static Future<void> editMessage(String convId, String messageId, String text) async {
    await messagesOf(convId).doc(messageId).update({'text': text.trim(), 'editedAt': FieldValue.serverTimestamp()});
    await _refreshPreview(convId);
  }

  // نەخۆش تەنها نامەی خۆی، بەڕێوەبەر هەر نامەیەک
  static Future<void> deleteMessage(String convId, String messageId) async {
    await messagesOf(convId).doc(messageId).delete();
    await _refreshPreview(convId);
    await FirebaseService.activity('سڕینەوەی نامەیەکی چات', '', caseId: convId);
  }

  // دەقی لیستی چاتەکان لەگەڵ دوایین نامەدا یەک دەخرێتەوە
  static Future<void> _refreshPreview(String convId) async {
    try {
      final q = await messagesOf(convId).orderBy('createdAt', descending: true).limit(1).get();
      final m = q.docs.isEmpty ? const <String, dynamic>{} : q.docs.first.data();
      await conversations.doc(convId).update({
        'lastText': _preview((m['text'] ?? '').toString(), m['image'] is Blob ? (m['image'] as Blob).bytes : null,
            m['audio'] is Blob ? (m['audio'] as Blob).bytes : null),
      });
    } catch (_) {}
  }

  static Future<void> markRead(String convId, {required bool byManager}) async {
    try {
      await conversations.doc(convId).update({byManager ? 'unreadManager' : 'unreadPatient': false});
    } catch (_) {}
  }

  static Future<void> closeConversation(String convId, Map<String, dynamic> conv) async {
    await conversations.doc(convId).update({
      'status': 'closed',
      'unreadManager': false,
      'closedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.activity(conv['type'] == typeChat ? 'داخستنی چات' : 'داخستنی ڕەخنە/گلەیی', (conv['patientName'] ?? '').toString());
  }

  // ---------------------------------------------------------------- فریاکەوتنی خێرا
  static Future<String> sendEmergency(UserAccount patient,
      {double? lat, double? lng, String note = '', Uint8List? audio, String audioMime = '', Uint8List? image, bool wantsDoctor = false}) async {
    final ref = await emergencies.add({
      'patientUid': patient.uid,
      'patientName': patient.name,
      'patientPhone': patient.phone,
      'address': patient.address,
      'lat': lat,
      'lng': lng,
      'note': note.trim(),
      if (audio != null) 'audio': Blob(audio),
      if (audio != null) 'audioMime': audioMime,
      if (image != null) 'image': Blob(image),
      if (wantsDoctor) 'wantsDoctor': true,
      'status': 'new',
      'alertedUids': <String>[],
      'alertedNames': <String>[],
      'readyUids': <String>[],
      'readyNames': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.notify(audience: 'managers', title: '🚨 فریاکەوتن: ${patient.name}', body: note.trim().isEmpty ? patient.phone : note.trim());
    await FirebaseService.activity('🚨 ناردنی داوای فریاکەوتن', patient.name);
    return ref.id;
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamPatientEmergencies(String uid) =>
      emergencies.where('patientUid', isEqualTo: uid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamActiveEmergencies() =>
      emergencies.where('status', whereIn: ['new', 'alerted', 'dispatched']).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAllEmergencies() => emergencies.snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamStaffEmergencies(String uid) =>
      emergencies.where('alertedUids', arrayContains: uid).snapshots();

  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamEmergency(String id) => emergencies.doc(id).snapshots();

  // بەڕێوەبەر/ئادمین: ئاگادارکردنەوەی ستاف
  static Future<void> alertStaff(String id, Map<String, dynamic> e, List<Map<String, String>> staff, String byName) async {
    if (staff.isEmpty) return;
    await emergencies.doc(id).update({
      'status': e['status'] == 'dispatched' ? 'dispatched' : 'alerted',
      'alertedUids': FieldValue.arrayUnion(staff.map((s) => s['uid']).toList()),
      'alertedNames': FieldValue.arrayUnion(staff.map((s) => s['name']).toList()),
      'handledBy': byName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final s in staff) {
      await FirebaseService.notify(
        recipientUid: s['uid']!,
        title: '🚨 فریاکەوتن: ${e['patientName'] ?? ''}',
        body: '${e['address'] ?? ''} · ${e['patientPhone'] ?? ''}',
      );
    }
    await FirebaseService.activity('🚨 ئاگادارکردنەوەی ستاف بۆ فریاکەوتن', '${e['patientName'] ?? ''} ← ${staff.map((s) => s['name']).join('، ')}');
  }

  // ستاف: «ئامادەم»
  static Future<void> markReady(String id, UserAccount staff) async {
    await emergencies.doc(id).update({
      'readyUids': FieldValue.arrayUnion([staff.uid]),
      'readyNames': FieldValue.arrayUnion([staff.name]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.notify(audience: 'managers', title: '✅ ${staff.name} ئامادەیە بۆ فریاکەوتن', body: '');
    await FirebaseService.activity('ئامادەبوون بۆ فریاکەوتن', staff.name);
  }

  // بەڕێوەبەر/ئادمین: ناردنی ستاف و ئاگادارکردنەوەی نەخۆش
  static Future<void> dispatch(String id, Map<String, dynamic> e, String staffName, int minutes, String message, String byName) async {
    await emergencies.doc(id).update({
      'status': 'dispatched',
      'dispatchedName': staffName,
      'etaMinutes': minutes,
      'messageToPatient': message.trim(),
      'dispatchedAt': FieldValue.serverTimestamp(),
      'handledBy': byName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.notify(
      recipientUid: (e['patientUid'] ?? '').toString(),
      title: '🚑 ستاف بەڕێوەیە',
      body: '$staffName لە ماوەی $minutes خولەکدا دەگات',
    );
    await FirebaseService.activity('🚑 ناردنی ستاف بۆ فریاکەوتن', '${e['patientName'] ?? ''} ← $staffName ($minutes خولەک)');
  }

  static Future<void> closeEmergency(String id, Map<String, dynamic> e, String byName) async {
    await emergencies.doc(id).update({'status': 'closed', 'closedBy': byName, 'updatedAt': FieldValue.serverTimestamp()});
    await FirebaseService.activity('داخستنی فریاکەوتن', (e['patientName'] ?? '').toString());
  }

  // ---------------------------------------------------------------- ستافی خەفەر
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamOnDuty() => onDuty.snapshots();

  // ئایا ئێستا ئەکتیڤە؟ (بێ until = بەڕێوەبەر دایناوە تا لای دەبات)
  static bool isDutyActive(Map<String, dynamic> d) {
    final now = DateTime.now();
    final from = d['from'], until = d['until'];
    if (from is Timestamp && now.isBefore(from.toDate())) return false;
    if (until is Timestamp && !now.isBefore(until.toDate())) return false;
    return true;
  }

  // ستاف خۆی: ئەکتیڤ بوون لە کاتژمێری X تا Y (تەنها سەری کاتژمێر)
  static Future<void> setMyDuty(UserAccount staff, DateTime from, DateTime until) async {
    await onDuty.doc(staff.uid).set({
      'name': staff.name,
      'staffRole': staff.staffRole,
      'phone': staff.phone,
      'since': FieldValue.serverTimestamp(),
      'from': Timestamp.fromDate(from),
      'until': Timestamp.fromDate(until),
      'bySelf': true,
    });
    await FirebaseService.activity('ستاف خۆی ئەکتیڤ کرد', '${staff.name} · ${_hm(from)} – ${_hm(until)}');
    await FirebaseService.notify(audience: 'managers', title: 'ستافێک ئەکتیڤ بوو', body: '${staff.name} · ${_hm(from)} – ${_hm(until)}');
  }

  static Future<void> clearMyDuty(UserAccount staff) async {
    await onDuty.doc(staff.uid).delete();
    await FirebaseService.activity('ستاف خۆی ناچالاک کرد', staff.name);
  }

  static String _hm(DateTime d) => '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:00';

  static Future<void> setOnDuty(UserAccount staff, bool on) async {
    if (on) {
      await onDuty.doc(staff.uid).set({
        'name': staff.name,
        'staffRole': staff.staffRole,
        'phone': staff.phone,
        'since': FieldValue.serverTimestamp(),
      });
    } else {
      await onDuty.doc(staff.uid).delete();
    }
    await FirebaseService.activity(on ? 'دانانی ستاف وەک خەفەر' : 'لابردنی ستاف لە خەفەر', staff.name);
  }
}
