// admin_service.dart
// بەشی ئادمین (بڕیاری خاوەن پڕۆژە ٢٠٢٦-١٢-٢٨):
//   • بەڕێوەبەر لە «بەشی ئادمین» ناوی سیانی، مۆبایل و کۆد دەنووسێت ← adminInvites/{phone}
//   • ئادمین بە هەمان ناو، مۆبایل و کۆد خۆی تۆمار دەکات ← داواکاری دێت بۆ بەڕێوەبەر
//   • بەڕێوەبەر دەسەڵاتەکان هەڵدەبژێرێت و ڕەزامەندی دەدات (adminPermissions/{uid}.on)
//   • هەر ٢٤ کاتژمێر جارێک ئادمین دەبێت کۆدەکە دووبارە بنووسێتەوە
//   • کێ لە خەتە: presence/{uid} (تەنها ستاف، تەنها بەڕێوەبەر دەیبینێت)

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_store.dart';
import 'accounts_service.dart';
import 'catalog.dart';
import 'firebase_service.dart';
import 'tr.dart';

// دەسەڵاتەکانی ئادمینی ئێستا (null = بەڕێوەبەری ڕاستەقینە، هەموو شتێکی هەیە)
class AdminMode {
  static Set<String>? perms;
  static String name = '';
  static bool get isAdmin => perms != null;
  static bool can(String p) => perms == null || perms!.contains(p);
  static bool get anyCase => AdminPerm.caseKeys.any(can);
}

class AdminPerm {
  static const dispatch = 'canDispatch';
  static const emergency = 'canEmergency';
  static const onDuty = 'canOnDuty';
  static const schedule = 'canSchedule';
  static const contact = 'canContact';
  static const activeCare = 'canActiveCare';
  static const doctorRequests = 'canDoctorRequests';
  static const doctorLinks = 'canDoctorLinks';
  static const lab = 'canLab';
  static const addPatient = 'canAddPatient';
  static const cash = 'canCash';
  static const vip = 'canVip';

  static const caseKeys = [dispatch, schedule, activeCare, doctorRequests, doctorLinks, lab, vip];

  // کلیل ← (ناو، ڕوونکردنەوە)
  static List<(String, String, String)> get all => [
        (dispatch, tr('ناردنی سەردان'), tr('داواکاری نوێ دەبینێت، ستاف و کات دیاری دەکات، سەردان هەڵدەوەشێنێتەوە')),
        (emergency, tr('فریاکەوتن'), tr('بینینی فریاکەوتن، ئاگادارکردنەوەی خەفەر و ناردنی ستاف')),
        (onDuty, tr('ستافی خەفەر'), tr('دانان و لابردنی ستاف لە خەفەر، ئاگاداری «هیچ کەس ئەکتیڤ نییە»')),
        (schedule, tr('خشتەی فایلە چالاکەکان ⚡'), tr('کاتەکانی ئەمڕۆ و سبەی و ناردنی ستاف بۆیان')),
        (contact, tr('پەیوەندی لەگەڵ نەخۆش'), tr('وەڵامدانەوەی سکاڵا و چات')),
        (activeCare, tr('فایلی چالاک'), tr('ڕەزامەندی لەسەر پلانی پەرستار و داخستنی کۆتایی')),
        (doctorRequests, tr('داواکارییەکانی دکتۆر'), tr('چارەسەر، ڕەچەتە، فەحس و پوختەی کۆتایی')),
        (doctorLinks, tr('پەیوەستکردنی دکتۆر بە نەخۆش'), tr('ڕەزامەندی لەسەر «زیادکردنی نەخۆش»ی دکتۆر')),
        (lab, tr('تاقیگە'), tr('ناردنی نموونە بۆ تاقیگە و ڕەزامەندی لەسەر ئەنجام')),
        (vip, tr('پەرستاری چاودێری VIP ⭐'), tr('داواکارییەکانی VIP، پەیوەندی بە نەخۆش، ڕەزامەندی لەسەر پلان و ناردنی شەفت (نرخ نابینێت)')),
        (addPatient, tr('زیادکردنی نەخۆش'), tr('تۆمارکردنی نەخۆش (بۆ نموونە بە تەلەفۆن) و ناردنی داواکاری بۆی')),
        (cash, tr('وەرگرتنی پارە لە ستاف'), tr('ستاف دەتوانێت پارەکەی ڕادەستی ئەم ئادمینە بکات؛ ئادمین دواتر ڕادەستی بەڕێوەبەری دەکات')),
      ];

  static String nameOf(String key) => all.firstWhere((e) => e.$1 == key, orElse: () => (key, key, '')).$2;
}

class AdminService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get invites => _db.collection('adminInvites');
  static CollectionReference<Map<String, dynamic>> get presence => _db.collection('presence');

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamInvites() => invites.snapshots();
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAdminUsers() =>
      FirebaseService.users.where('staffRole', isEqualTo: Catalog.roleAdmin).snapshots();

  // بەڕێوەبەر: ئادمینی نوێ (پێش تۆمارکردن)
  static Future<void> addInvite(String name, String phone, String code) async {
    final p = AppStore.canonicalPhone(phone);
    await invites.doc(p).set({
      'name': AppStore.normalizeName(name),
      'phone': p,
      'code': AppStore.normalizeDigits(code.trim()),
      'status': 'waiting',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.audit('زیادکردنی ئادمینی نوێ', '${AppStore.normalizeName(name)} ($p)');
  }

  static Future<void> deleteInvite(String phone, String name) async {
    await invites.doc(phone).delete();
    await FirebaseService.audit('سڕینەوەی بانگهێشتی ئادمین', '$name ($phone)');
  }

  // بەڕێوەبەر: ڕەزامەندی + دەسەڵاتەکان ← ئادمین دەتوانێت بچێتە ژوورەوە
  static Future<void> approveAdmin(UserAccount u, List<String> on) async {
    final inv = (await invites.doc(u.phone).get()).data();
    final code = (inv?['code'] ?? '').toString();
    if (code.isEmpty) throw tr('بانگهێشتی ئەم ئادمینە نەدۆزرایەوە');
    final batch = _db.batch();
    batch.update(FirebaseService.users.doc(u.uid), {
      'status': 'approved',
      'staffRole': Catalog.roleAdmin,
      'approvedAt': FieldValue.serverTimestamp(),
      'inviteCode': FieldValue.delete(),
    });
    batch.set(FirebaseService.adminCodes.doc(u.uid), {'code': code, 'updatedAt': FieldValue.serverTimestamp()});
    batch.set(FirebaseService.adminPermissions.doc(u.uid), {'on': on, 'updatedAt': FieldValue.serverTimestamp()});
    batch.update(invites.doc(u.phone), {'status': 'approved', 'uid': u.uid});
    await batch.commit();
    await AccountsService.setReceiver(u.uid, u.name, on.contains(AdminPerm.cash));
    await FirebaseService.audit('ڕەزامەندی ئادمین', '${u.name}: ${on.map(AdminPerm.nameOf).join('، ')}', targetId: u.uid);
    await FirebaseService.notify(recipientUid: u.uid, title: 'ئەکاونتەکەت پەسەند کرا', body: 'دەتوانیت وەک ئادمین بچیتە ژوورەوە');
  }

  static Future<void> setPerms(String uid, String name, List<String> on) async {
    await FirebaseService.adminPermissions.doc(uid).set({'on': on, 'updatedAt': FieldValue.serverTimestamp()});
    await AccountsService.setReceiver(uid, name, on.contains(AdminPerm.cash));
    await FirebaseService.audit('گۆڕینی دەسەڵاتی ئادمین', '$name: ${on.isEmpty ? '—' : on.map(AdminPerm.nameOf).join('، ')}', targetId: uid);
  }

  // گۆڕینی کۆد: دانیشتنەکەی دەسڕدرێتەوە، بۆیە دەستبەجێ دەبێت کۆدە نوێیەکە بنووسێت
  static Future<void> changeCode(UserAccount u, String code) async {
    final c = AppStore.normalizeDigits(code.trim());
    await FirebaseService.adminCodes.doc(u.uid).set({'code': c, 'updatedAt': FieldValue.serverTimestamp()});
    try {
      await invites.doc(u.phone).update({'code': c});
    } catch (_) {}
    try {
      await FirebaseService.adminSessions.doc(u.uid).delete();
    } catch (_) {}
    await FirebaseService.audit('گۆڕینی کۆدی ئادمین', u.name, targetId: u.uid);
  }

  // ئادمین: دووبارە نووسینەوەی کۆد (هەر ٢٤ کاتژمێر)
  static Future<void> renewSession(String uid, String code) async {
    await FirebaseService.adminSessions.doc(uid).set({
      'code': AppStore.normalizeDigits(code.trim()),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamSession(String uid) => FirebaseService.adminSessions.doc(uid).snapshots();

  static DateTime? sessionUntil(Map<String, dynamic>? s) {
    final t = s?['createdAt'];
    return t is Timestamp ? t.toDate().add(const Duration(hours: 24)) : null;
  }

  // ---------------------------------------------------------------- کێ لە خەتە
  static Timer? _beat;
  static void startPresence(UserAccount a) {
    _beat?.cancel();
    Future<void> once() async {
      try {
        await presence.doc(a.uid).set({'name': a.name, 'staffRole': a.staffRole, 'lastSeen': FieldValue.serverTimestamp()});
      } catch (_) {}
    }

    once();
    _beat = Timer.periodic(const Duration(minutes: 5), (_) => once());
  }

  static void stopPresence() {
    _beat?.cancel();
    _beat = null;
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamPresence() => presence.snapshots();
  static bool isOnline(dynamic lastSeen) => lastSeen is Timestamp && DateTime.now().difference(lastSeen.toDate()) < const Duration(minutes: 6);

  static String lastSeenText(dynamic lastSeen) {
    if (lastSeen is! Timestamp) return tr('هەرگیز نەبینراوە');
    final d = DateTime.now().difference(lastSeen.toDate());
    if (d.inMinutes < 60) return tr('دوایین جار {0} خولەک لەمەوبەر', [d.inMinutes]);
    if (d.inHours < 24) return tr('دوایین جار {0} کاتژمێر لەمەوبەر', [d.inHours]);
    return tr('دوایین جار {0}', [AppStore.formatTimestamp(lastSeen)]);
  }
}
