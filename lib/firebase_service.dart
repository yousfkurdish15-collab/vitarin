// firebase_service.dart
// هەموو پەیوەندییەکان لەگەڵ Firebase لێرەن، بۆ ئەوەی شاشەکان ڕاستەوخۆ دەست لە داتابەیس نەدەن.
//
// پێکهاتەی داتابەیس (Firestore):
//   users/{uid}                   نەخۆش و ستاف (role: patient | staff)
//   registrationReviews/{uid}     پوختەی تۆمارکردنی ستاف بۆ ئادمین (تەنها ناو، شوێن، تەمەن، مۆبایل)
//   admins/{uid}                  بەڕێوەبەرەکان (تەنها لە Firebase Console دروست دەکرێن)
//   cases/{id}                    فایلی سەردان: بە ناردنی هەر داواکارییەک خۆکارانە دروست دەبێت
//   cases/{id}/visits/{id}        هەر سەردانێکی ستاف (وەڵام، پێوانەکان، کردارەکان، دەرمان، پارەدان)
//   cases/{id}/lab/results        ئەنجامی تاقیگە (نەخۆش تەنها دوای بڵاوکردنەوە دەیبینێت)
//   payments/{id}                 تۆماری پارەدان بۆ ڕاپۆرت
//   files/{id}                    فایلە کەسییەکانی نەخۆش
//   notifications/{id}            ئاگادارکردنەوەکانی ناو ئەپ
//   labTests/{id}, labPrices/{id} فەحسەکان و نرخیان
//   catalogItems/{id}             لیستە گۆڕاوەکان (catalog.dart)
//   blocked, blockedEmails        بلۆک (باندی ژمارە و ئیمەیڵ)
//   phoneAccounts/{phone}         ژمارەی خولی ئەکاونت (دوای سڕینەوە لەلایەن بەڕێوەبەرەوە زیاد دەبێت)
//   adminPermissions, auditLogs   دەسەڵات و تۆماری کردارەکانی بەڕێوەبەر
//
// ⚠️ یاسای ٢٠ خولەک و ١٥ خولەک لەم وەشانەدا وەک نموونە لە ناو ئەپ جێبەجێ دەکرێن
// (کاتێک کەسێک ئەپەکە دەکاتەوە). لە کاتی بڵاوکردنەوە بە Cloud Functions دەگوازرێنەوە بۆ سێرڤەر.

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app_store.dart';
import 'care_service.dart';
import 'catalog.dart';

enum AuthResult {
  ok, // نەخۆش چووە ژوورەوە
  staff, // ستافی پەسەندکراو چووە ژوورەوە
  manager, // بەڕێوەبەر چووە ژوورەوە
  wrongAdminCode, // کۆدی چوونەژوورەوەی ئادمین هەڵەیە
  useAdminLogin, // ئادمین دەبێت لە دوگمەی «ئادمین»ەوە بچێتە ژوورەوە
  notAdmin, // ئەم ئەکاونتە ئادمین نییە
  wrongCredentials,
  phoneExists,
  emailExists, // ئەم ئیمەیڵە پێشتر بۆ ئەکاونتێکی تر تۆمار کراوە
  emailNotVerified, // ئیمەیڵەکە هێشتا بە لینک پشتڕاست نەکراوەتەوە
  cooldown, // ئەکاونتێک بەم ژمارە/ئیمەیڵە لە ٢٤ کاتژمێری ڕابردوودا سڕایەوە
  phoneNotVerified, // ژمارەکە بە کۆدی SMS پشتڕاست نەکراوەتەوە
  blocked,
  notFound,
  staffPending,
  notManager,
  network,
  tooManyAttempts,
  error,
}

class AuthOutcome {
  final AuthResult result;
  final UserAccount? account;
  final String? message;
  const AuthOutcome(this.result, {this.account, this.message});
}

// دۆخەکانی فایلی سەردان
class CaseStatus {
  static const String newCase = 'new'; // چاوەڕێی ناردنی ستاف
  static const String assigned = 'assigned'; // نێردراوە بۆ ستافێک
  static const String followUp = 'followUp'; // سەردان داخرا، بەڵام بەدواداچوونی پێویستە
  static const String closed = 'closed'; // تەواو بوو
}

// وەڵامی ستاف بۆ ناردن (یاسای ٢٠ خولەک)
class VisitResponse {
  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String rejected = 'rejected';
  static const String autoRejected = 'auto_rejected';
}

// قۆناغەکانی سەردان: sent ← accepted ← working ← payment ← closed
class VisitStage {
  static const String sent = 'sent';
  static const String accepted = 'accepted';
  static const String working = 'working';
  static const String payment = 'payment';
  static const String closed = 'closed';
}

// قۆناغەکانی تاقیگە
class LabStatus {
  static const String requested = 'requested'; // نەخۆش داوای کرد، هێشتا خوێن وەرنەگیراوە
  static const String managerReview = 'manager_review'; // خوێن وەرگیرا، چاوەڕێی پەسەندی بەڕێوەبەر
  static const String approvedForLab = 'approved_for_lab';
  static const String resultsReceived = 'results_received';
  static const String resultApproved = 'result_approved';
  static const String released = 'released'; // نەخۆش دەیبینێت
}

class FirebaseService {
  static const int responseMinutes = 20; // یاسای ٢٠ خولەک
  static const int closeMinutes = 15; // یاسای ١٥ خولەک
  static const int staffHistoryHours = 48; // پەرستار مێژووی ٢ ڕۆژ دەبینێت
  static const int staffOpenHoursBefore = 2; // فایل ٢ کاتژمێر پێش کاتی سەردان بۆ ستاف دەکرێتەوە

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get users => _db.collection('users');
  static CollectionReference<Map<String, dynamic>> get reviews => _db.collection('registrationReviews');
  static CollectionReference<Map<String, dynamic>> get admins => _db.collection('admins');
  // ئیمەیڵ ← ئەکاونت: بۆ چوونەژوورەوە بە ئیمەیڵ (تەنها دوای پشتڕاستکردنەوە بە لینک)
  static CollectionReference<Map<String, dynamic>> get emailLogins => _db.collection('emailLogins');

  // کۆدی SMS پێویستی بە پلانی Blaze ە (billing-not-enabled). کە چووینە سەر Blaze بیکە بە true.
  static const bool smsVerificationEnabled = false;

  // ناونیشانی ئەپ کە لینکی ئیمەیڵ دەیکاتەوە
  static const String appUrl = 'https://yousfkurdish15-collab.github.io/vitarin/';
  static CollectionReference<Map<String, dynamic>> get cases => _db.collection('cases');
  static CollectionReference<Map<String, dynamic>> get files => _db.collection('files');
  static CollectionReference<Map<String, dynamic>> get payments => _db.collection('payments');
  static CollectionReference<Map<String, dynamic>> get notifications => _db.collection('notifications');
  static CollectionReference<Map<String, dynamic>> get labTests => _db.collection('labTests');
  static CollectionReference<Map<String, dynamic>> get labPrices => _db.collection('labPrices');
  // نرخی بنەڕەتی خزمەتگوزاری و کردارەکان (تەنها بەڕێوەبەر و ستاف دەیبینن، نەخۆش نا)
  static CollectionReference<Map<String, dynamic>> get servicePrices => _db.collection('servicePrices');
  // حساباتی هەر سەردانێک: cases/{id}/billing/{visitId} (نەخۆش ناتوانێت بیخوێنێتەوە)
  static CollectionReference<Map<String, dynamic>> billingOf(String caseId) => cases.doc(caseId).collection('billing');
  static CollectionReference<Map<String, dynamic>> get blocked => _db.collection('blocked');
  static CollectionReference<Map<String, dynamic>> get blockedNames => _db.collection('blockedNames'); // کۆن: ناو چیتر باند ناکرێت
  static CollectionReference<Map<String, dynamic>> get blockedEmails => _db.collection('blockedEmails');
  // کە بەڕێوەبەر بەکارهێنەرێک دەسڕێتەوە، ئەکاونتە کۆنەکەی Firebase Auth دەمێنێت (سڕینەوەی پێویستی بە Functions ە).
  // بۆ ئەوەی هەمان ژمارە بتوانێت دووبارە تۆمار بکات، gen زیاد دەکرێت و ئیمەیڵی ناوخۆیی نوێ بەکاردێت.
  static CollectionReference<Map<String, dynamic>> get phoneAccounts => _db.collection('phoneAccounts');
  static CollectionReference<Map<String, dynamic>> get adminPermissions => _db.collection('adminPermissions');
  static CollectionReference<Map<String, dynamic>> get auditLogs => _db.collection('auditLogs');
  // تۆماری هەموو کارەکان: کێ، چی، کەی (تەنها بەڕێوەبەر دەیبینێت)
  static CollectionReference<Map<String, dynamic>> get activityLogs => _db.collection('activityLogs');
  // هۆکاری دانەخستن بۆ ئەو سەردانانەی بە خۆکار داخران (ستاف دەبێت بینووسێت)
  static CollectionReference<Map<String, dynamic>> get lateNotes => _db.collection('lateNotes');
  // ٢٤ کاتژمێر دوای سڕینەوەی ئەکاونت: p_07xxxxxxxxx و e_email
  static CollectionReference<Map<String, dynamic>> get cooldowns => _db.collection('cooldowns');
  static const int cooldownHours = 24;

  // ئەو کەسەی ئێستا لە ژوورەوەیە (بۆ تۆماری کارەکان)
  static String _actorName = '';
  static String _actorRole = '';
  // کۆدی چوونەژوورەوەی هەر ئادمینێک (تەنها بەڕێوەبەر دەیبینێت و دەیگۆڕێت)
  static CollectionReference<Map<String, dynamic>> get adminCodes => _db.collection('adminCodes');
  // دانیشتنی ئادمین: تەنها کاتێک دروست دەبێت کە کۆدەکە ڕاست بێت (لە یاساکانی Firestore پشکنراوە)
  static CollectionReference<Map<String, dynamic>> get adminSessions => _db.collection('adminSessions');

  static CollectionReference<Map<String, dynamic>> visitsOf(String caseId) => cases.doc(caseId).collection('visits');
  static DocumentReference<Map<String, dynamic>> labResultsOf(String caseId) =>
      cases.doc(caseId).collection('lab').doc('results');

  static String? get currentUid => _auth.currentUser?.uid;

  static Timestamp _inMinutes(int minutes) => Timestamp.fromDate(DateTime.now().add(Duration(minutes: minutes)));

  // نەخۆش و ستاف بە ژمارەی مۆبایل دەچنە ژوورەوە؛ Firebase ئیمەیڵ دەوێت، بۆیە ژمارەکە دەکرێتە ئیمەیڵ.
  // ئەم ئیمەیڵە بوونی نییە و هیچ نامەیەک بۆی نانێردرێت. (ئیمەیڵی ڕاستەقینەی نەخۆش جیا هەڵدەگیرێت.)
  static String emailForPhone(String phone, [int gen = 0]) =>
      '${AppStore.toInternationalPhone(phone)}${gen > 0 ? '.r$gen' : ''}@vitarin.app';

  static Future<String> authEmailForPhone(String phone) async {
    final p = AppStore.canonicalPhone(phone);
    if (p.isEmpty) return emailForPhone(phone);
    try {
      final gen = (await phoneAccounts.doc(p).get()).data()?['gen'];
      return emailForPhone(phone, gen is num ? gen.toInt() : 0);
    } on FirebaseException catch (e) {
      // یاسا نوێیەکانی Firestore هێشتا بڵاو نەکراونەتەوە
      if (e.code == 'permission-denied') return emailForPhone(phone);
      rethrow;
    }
  }

  // ---------------------------------------------------------------- پشتڕاستکردنەوەی ئیمەیڵ
  // لینکێکی بەخۆڕایی دەنێردرێت بۆ ئیمەیڵە ڕاستەقینەکە؛ کردنەوەی لینکەکە ئیمەیڵەکە پشتڕاست دەکاتەوە
  static Future<void> sendEmailVerificationLink(String email) async {
    final e = email.trim().toLowerCase();
    try {
      await _auth.sendSignInLinkToEmail(
        email: e,
        actionCodeSettings: ActionCodeSettings(url: '$appUrl?verifyEmail=${Uri.encodeComponent(e)}', handleCodeInApp: true),
      );
    } catch (_) {}
  }

  // کاتێک ئەپ بە لینکی ئیمەیڵ دەکرێتەوە: true = پشتڕاست کرایەوە، false = هەڵە، null = لینک نییە
  static Future<bool?> handleEmailVerificationLink() async {
    final link = Uri.base.toString();
    final email = Uri.base.queryParameters['verifyEmail'];
    if (email == null || email.isEmpty || !_auth.isSignInWithEmailLink(link)) return null;
    try {
      await _auth.signOut();
      final cred = await _auth.signInWithEmailLink(email: email, emailLink: link);
      final temp = cred.user!;
      await emailLogins.doc(email.toLowerCase()).update({'verified': true});
      // ئەکاونتە کاتییەکە (تەنها بۆ پشتڕاستکردنەوە دروست بوو) دەسڕدرێتەوە
      if (cred.additionalUserInfo?.isNewUser == true) {
        try {
          await temp.delete();
        } catch (_) {}
      }
      await _auth.signOut();
      return true;
    } catch (_) {
      try {
        await _auth.signOut();
      } catch (_) {}
      return false;
    }
  }

  static bool _hasPassword(User user) => user.providerData.any((p) => p.providerId == 'password');

  // ---------------------------------------------------------------- کۆدی SMS
  // کۆدێکی ٦ ژمارەیی دەنێرێت بۆ مۆبایلەکە (reCAPTCHA ی نادیار لە وێبدا)
  static Future<ConfirmationResult> sendSmsCode(String phone) =>
      _auth.signInWithPhoneNumber('+${AppStore.toInternationalPhone(phone)}');

  // پێش ناردنی SMS: بۆ ئەوەی کۆد بە فیڕۆ نەڕوات
  static Future<AuthOutcome?> precheckRegistration(UserAccount draft) async {
    try {
      if (await isBlocked(draft.phone, draft.email)) {
        return const AuthOutcome(AuthResult.blocked);
      }
      final left = await cooldownLeft(draft.phone, draft.email);
      if (left != null) return AuthOutcome(AuthResult.cooldown, message: _hoursText(left));
      return null;
    } catch (_) {
      return const AuthOutcome(AuthResult.network);
    }
  }

  // ئەگەر ئەکاونتێک بەم ژمارە یان ئیمەیڵە لە ٢٤ کاتژمێری ڕابردوودا سڕابێتەوە، ماوەی ماوە
  static Future<Duration?> cooldownLeft(String phone, String email) async {
    final keys = ['p_${AppStore.canonicalPhone(phone)}', if (email.trim().isNotEmpty) 'e_${email.trim().toLowerCase()}'];
    Duration? longest;
    for (final k in keys) {
      final d = await cooldowns.doc(k).get();
      final until = d.data()?['until'];
      if (until is Timestamp) {
        final left = until.toDate().difference(DateTime.now());
        if (left > Duration.zero && (longest == null || left > longest)) longest = left;
      }
    }
    return longest;
  }

  static String _hoursText(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '$h کاتژمێر و $m خولەک' : '$m خولەک';
  }

  // ئەکاونتێکی تەنها-مۆبایل کە لە کاتی تۆمارکردن یان لەبیرچوونی پاسۆرد دروست بووە و بەکار نایەت
  static Future<void> _discardPhoneOnly(User user) async {
    try {
      if (!_hasPassword(user)) await user.delete();
    } catch (_) {}
    await _auth.signOut();
  }

  // لەبیرچوونی پاسۆرد: دوای پشتڕاستکردنەوەی کۆدی SMS پاسۆردی نوێ دادەنرێت
  static Future<AuthOutcome> resetPasswordAfterSms(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null || user.phoneNumber == null) return const AuthOutcome(AuthResult.phoneNotVerified);
    if (!_hasPassword(user)) {
      await _discardPhoneOnly(user);
      return const AuthOutcome(AuthResult.notFound);
    }
    try {
      await user.updatePassword(newPassword);
      await _auth.signOut();
      return const AuthOutcome(AuthResult.ok);
    } on FirebaseAuthException catch (e) {
      await _auth.signOut();
      return AuthOutcome(_authError(e), message: e.message);
    }
  }

  static Future<void> cancelSmsSession() async {
    final user = _auth.currentUser;
    if (user != null) await _discardPhoneOnly(user);
  }

  static String phoneFromEmail(String? email) {
    if (email == null || !email.contains('@')) return '';
    return AppStore.canonicalPhone(email.split('@').first.split('.').first);
  }

  static String nameKey(String name) => AppStore.normalizeName(name).replaceAll('/', '_');

  static AuthResult _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
      case 'INVALID_LOGIN_CREDENTIALS':
        return AuthResult.wrongCredentials;
      case 'email-already-in-use':
        return AuthResult.phoneExists;
      case 'network-request-failed':
        return AuthResult.network;
      case 'too-many-requests':
      case 'quota-exceeded':
        return AuthResult.tooManyAttempts;
      default:
        return AuthResult.error;
    }
  }

  // ---------------------------------------------------------------- تۆماری کردارەکان و ئاگادارکردنەوە
  // تۆماری کردارە گرنگەکانی بەڕێوەبەر (بەپێی بەڵگەنامە: audit log)
  static Future<void> activity(String action, String details, {String caseId = ''}) async {
    final uid = currentUid;
    if (uid == null) return;
    try {
      await activityLogs.add({
        'byUid': uid,
        'byName': _actorName,
        'byRole': _actorRole,
        'action': action,
        'details': details,
        'caseId': caseId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamActivityLogs() =>
      activityLogs.orderBy('createdAt', descending: true).limit(300).snapshots();

  static Future<void> audit(String action, String details, {String targetId = ''}) async {
    await activity(action, details, caseId: targetId);
    try {
      await auditLogs.add({
        'action': action,
        'details': details,
        'targetId': targetId,
        'managerUid': currentUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // تۆمارنەکردنی لۆگ نابێت کارە سەرەکییەکە ڕابگرێت
    }
  }

  // ئاگادارکردنەوەی ناو ئەپ. recipientUid بۆ کەسێکی دیاریکراو، یان audience = 'managers'
  static Future<void> notify({
    String recipientUid = '',
    String audience = '',
    required String title,
    required String body,
    String caseId = '',
  }) async {
    try {
      await notifications.add({
        'recipientUid': recipientUid,
        'audience': audience,
        'senderUid': currentUid ?? '',
        'title': title,
        'body': body,
        'caseId': caseId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyNotifications(String uid) =>
      notifications.where('recipientUid', isEqualTo: uid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamManagerNotifications() =>
      notifications.where('audience', isEqualTo: 'managers').snapshots();

  static Future<void> markNotificationRead(String id) => notifications.doc(id).update({'read': true});

  // ---------------------------------------------------------------- بلۆک
  // باند تەنها بە ژمارەی مۆبایل و ئیمەیڵە (نەک بە ناو، چونکە خەڵکی تر هەمان ناویان هەیە)
  static Future<bool> isBlocked(String phone, String email) async {
    final p = AppStore.canonicalPhone(phone);
    if (p.isNotEmpty && (await blocked.doc(p).get()).exists) return true;
    final e = email.trim().toLowerCase();
    if (e.isEmpty || e.contains('/')) return false;
    try {
      return (await blockedEmails.doc(e).get()).exists;
    } on FirebaseException catch (err) {
      if (err.code == 'permission-denied') return false; // یاسا نوێیەکان هێشتا بڵاو نەکراونەتەوە
      rethrow;
    }
  }

  // ---------------------------------------------------------------- تۆمارکردن
  static Future<AuthOutcome> registerPatient(UserAccount draft, String password, {Uint8List? photo}) =>
      _register(
        draft..role = 'patient'..status = '',
        password,
        extra: {if (photo != null) 'photo': Blob(photo)},
      );

  // ستاف: وێنەی ناسنامە یان کارتی تەندروستی پێویستە. داواکارییەکە دەچێتە pending
  // ستاف: وێنەی ناسنامە نانێردرێت (بۆ کەمکردنەوەی تێچوو)؛ بەڕێوەبەر پێش پەسەندکردن خۆی دەپشکنێت
  static Future<AuthOutcome> registerStaff(UserAccount draft, String password) async {
    final outcome = await _register(
      draft..role = 'staff'..status = 'pending',
      password,
      extra: {'requestedRole': draft.staffRole},
      afterCreate: (uid) async {
        // پوختەیەک بۆ ئادمین: تەنها ناو، شوێن، تەمەن و مۆبایل (بەپێی بەڵگەنامە)
        await reviews.doc(uid).set({
          'name': draft.name,
          'phone': draft.phone,
          'age': draft.age,
          'address': draft.address,
          'requestedRole': draft.staffRole,
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
        });
        await notify(audience: 'managers', title: 'داواکاری ستافی نوێ', body: '${draft.name} داوای تۆمارکردنی کردووە');
      },
    );
    // ستاف لە ژوورەوە دەمێنێتەوە لەسەر شاشەی چاوەڕوانی (StaffPendingScreen) تا پەسەند دەکرێت
    return outcome;
  }

  // ئادمین: بە هەمان ناوی سیانی، مۆبایل و کۆدەی بەڕێوەبەر نووسیویەتی خۆی تۆمار دەکات ← داواکاری بۆ بەڕێوەبەر
  static Future<AuthOutcome> registerAdmin(String name, String phone, String password, String code) async {
    final draft = UserAccount(name: name, phone: phone, role: 'staff', status: 'pending', staffRole: Catalog.roleAdmin);
    final outcome = await _register(
      draft,
      password,
      extra: {'requestedRole': Catalog.roleAdmin, 'inviteCode': AppStore.normalizeDigits(code.trim())},
      afterCreate: (uid) async {
        await notify(audience: 'managers', title: 'داواکاری ئادمینی نوێ', body: '${draft.name} تۆماری کرد، دەسەڵاتەکانی دیاری بکە');
      },
    );
    if (outcome.result == AuthResult.ok) {
      await _auth.signOut();
      return outcome;
    }
    // یاساکان ڕەتیان کردەوە: ناو/مۆبایل/کۆد وەک ئەوەی بەڕێوەبەر نییە (ئەگەر بلۆک نەبێت)
    if (outcome.result == AuthResult.blocked && !(await isBlocked(phone, ''))) return const AuthOutcome(AuthResult.wrongAdminCode);
    return outcome;
  }

  static Future<AuthOutcome> _register(
    UserAccount draft,
    String password, {
    required Map<String, dynamic> extra,
    Future<void> Function(String uid)? afterCreate,
  }) async {
    draft.phone = AppStore.canonicalPhone(draft.phone);
    draft.name = AppStore.normalizeName(draft.name);
    draft.email = draft.email.trim().toLowerCase();
    try {
      if (await isBlocked(draft.phone, draft.email)) {
        await cancelSmsSession();
        return const AuthOutcome(AuthResult.blocked);
      }
      if (draft.email.isNotEmpty && (await emailLogins.doc(draft.email).get()).exists) {
        await cancelSmsSession();
        return const AuthOutcome(AuthResult.emailExists);
      }

      // ئیمەیڵی Firebase هەمیشە لە ژمارەکەوە دروست دەکرێت (ژمارەی دووبارە ڕەتدەکرێتەوە)
      final User user;
      if (smsVerificationEnabled) {
        // ژمارەکە پێشتر بە کۆدی SMS پشتڕاست کراوەتەوە (verifyPhoneWithSms)
        final current = _auth.currentUser;
        if (current == null || current.phoneNumber != '+${AppStore.toInternationalPhone(draft.phone)}') {
          return const AuthOutcome(AuthResult.phoneNotVerified);
        }
        if (_hasPassword(current)) {
          await _auth.signOut();
          return const AuthOutcome(AuthResult.phoneExists);
        }
        try {
          await current.linkWithCredential(EmailAuthProvider.credential(email: await authEmailForPhone(draft.phone), password: password));
        } on FirebaseAuthException catch (e) {
          await _discardPhoneOnly(current);
          if (e.code == 'email-already-in-use' || e.code == 'credential-already-in-use') {
            return const AuthOutcome(AuthResult.phoneExists);
          }
          return AuthOutcome(_authError(e), message: e.message);
        }
        await current.getIdToken(true); // بۆ ئەوەی یاساکان ئیمەیڵەکە ببینن
        user = current;
      } else {
        final cred = await _auth.createUserWithEmailAndPassword(email: await authEmailForPhone(draft.phone), password: password);
        user = cred.user!;
      }
      draft.uid = user.uid;
      var mappingSaved = false;
      try {
        await users.doc(user.uid).set({
          ...draft.toMap(),
          ...extra,
          'createdAt': FieldValue.serverTimestamp(),
        });
        if (draft.email.isNotEmpty) {
          await emailLogins.doc(draft.email).set({'uid': user.uid, 'authEmail': user.email, 'verified': false});
          mappingSaved = true;
        }
        if (afterCreate != null) await afterCreate(user.uid);
      } catch (e) {
        if (mappingSaved) {
          try {
            await emailLogins.doc(draft.email).delete();
          } catch (_) {}
        }
        await user.delete();
        await _auth.signOut();
        rethrow;
      }
      if (draft.email.isNotEmpty) await sendEmailVerificationLink(draft.email);
      _setActor(draft);
      await activity(draft.role == 'patient' ? 'خۆتۆمارکردنی نەخۆش' : 'داواکاری تۆمارکردنی ستاف', '${draft.name} (${draft.phone})');
      return AuthOutcome(AuthResult.ok, account: draft);
    } on FirebaseAuthException catch (e) {
      return AuthOutcome(_authError(e), message: e.message);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return const AuthOutcome(AuthResult.blocked);
      if (e.code == 'unavailable') return const AuthOutcome(AuthResult.network);
      return AuthOutcome(AuthResult.error, message: e.message);
    } catch (e) {
      return AuthOutcome(AuthResult.error, message: e.toString());
    }
  }

  // ---------------------------------------------------------------- چوونەژوورەوە
  static bool _isAdminAccount(AuthOutcome o) =>
      o.result == AuthResult.staff && o.account?.staffRole == Catalog.roleAdmin;

  // چوونەژوورەوە بە ژمارەی مۆبایل یان بە ئیمەیڵ (ئەگەر @ ی تێدابێت)
  static Future<AuthOutcome> signIn(String phoneOrEmail, String password) async {
    try {
      final input = phoneOrEmail.trim();
      final byEmail = input.contains('@');
      final String authEmail;
      if (byEmail) {
        final email = input.toLowerCase();
        final data = (await emailLogins.doc(email).get()).data();
        final mapped = data?['authEmail'];
        if (mapped is! String) return const AuthOutcome(AuthResult.wrongCredentials);
        // بە ئیمەیڵ تەنها دوای پشتڕاستکردنەوەی لینکەکە؛ لینکێکی نوێ دەنێردرێت
        if (data?['verified'] != true) {
          await sendEmailVerificationLink(email);
          return const AuthOutcome(AuthResult.emailNotVerified);
        }
        authEmail = mapped;
      } else {
        authEmail = await authEmailForPhone(input);
      }
      final cred = await _auth.signInWithEmailAndPassword(email: authEmail, password: password);
      final outcome = await _loadSignedInUser(cred.user!);
      // ئادمین لێرەوە ناچێتە ژوورەوە؛ کۆدی جیای خۆی هەیە
      if (_isAdminAccount(outcome)) {
        await _auth.signOut();
        return const AuthOutcome(AuthResult.useAdminLogin);
      }
      return outcome;
    } on FirebaseAuthException catch (e) {
      return AuthOutcome(_authError(e), message: e.message);
    } on FirebaseException catch (e) {
      await _auth.signOut();
      return AuthOutcome(e.code == 'unavailable' ? AuthResult.network : AuthResult.error, message: e.message);
    }
  }

  // چوونەژوورەوەی ئادمین: مۆبایل + پاسۆرد + کۆدی ئادمین کە بەڕێوەبەر دایناوە
  static Future<AuthOutcome> signInAdmin(String phone, String password, String code) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(email: await authEmailForPhone(phone), password: password);
      final outcome = await _loadSignedInUser(cred.user!);
      if (outcome.result != AuthResult.staff) return outcome;
      if (!_isAdminAccount(outcome)) {
        await _auth.signOut();
        return const AuthOutcome(AuthResult.notAdmin);
      }
      try {
        // یاساکان تەنها ڕێگە دەدەن ئەگەر کۆدەکە وەک ئەوەی بەڕێوەبەر بێت
        await adminSessions.doc(cred.user!.uid).set({
          'code': AppStore.normalizeDigits(code.trim()),
          'createdAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (e) {
        await _auth.signOut();
        if (e.code == 'permission-denied') return const AuthOutcome(AuthResult.wrongAdminCode);
        return AuthOutcome(e.code == 'unavailable' ? AuthResult.network : AuthResult.error, message: e.message);
      }
      await audit('چوونەژوورەوەی ئادمین', outcome.account!.name, targetId: cred.user!.uid);
      return outcome;
    } on FirebaseAuthException catch (e) {
      return AuthOutcome(_authError(e), message: e.message);
    } on FirebaseException catch (e) {
      await _auth.signOut();
      return AuthOutcome(e.code == 'unavailable' ? AuthResult.network : AuthResult.error, message: e.message);
    }
  }

  // بەڕێوەبەر کۆدی ئادمین دادەنێت یان دەیگۆڕێت (دانیشتنە کۆنەکان بە خۆکار بەتاڵ دەبن)
  static Future<void> setAdminCode(String uid, String name, String code) async {
    await adminCodes.doc(uid).set({'code': AppStore.normalizeDigits(code.trim()), 'updatedAt': FieldValue.serverTimestamp()});
    await audit('گۆڕینی کۆدی ئادمین', name, targetId: uid);
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamAdminCode(String uid) => adminCodes.doc(uid).snapshots();

  static Future<AuthOutcome> signInManager(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      final isAdmin = (await admins.doc(cred.user!.uid).get()).exists;
      if (!isAdmin) {
        await _auth.signOut();
        return const AuthOutcome(AuthResult.notManager);
      }
      await _setManagerActor(cred.user!.uid);
      return const AuthOutcome(AuthResult.manager);
    } on FirebaseAuthException catch (e) {
      return AuthOutcome(_authError(e), message: e.message);
    } on FirebaseException catch (e) {
      await _auth.signOut();
      return AuthOutcome(e.code == 'unavailable' ? AuthResult.network : AuthResult.error, message: e.message);
    }
  }

  static Future<AuthOutcome?> restoreSession() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    try {
      if ((await admins.doc(user.uid).get()).exists) {
        await _setManagerActor(user.uid);
        return const AuthOutcome(AuthResult.manager);
      }
      final outcome = await _loadSignedInUser(user);
      // ئادمین تەنها ئەگەر دانیشتنێکی ڕاستی هەبێت (بە کۆد چووبێتە ژوورەوە)
      if (_isAdminAccount(outcome) && !(await adminSessions.doc(user.uid).get()).exists) {
        await _auth.signOut();
        return null;
      }
      return (outcome.result == AuthResult.ok || outcome.result == AuthResult.staff || outcome.result == AuthResult.staffPending) ? outcome : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _setManagerActor(String uid) async {
    try {
      final d = await admins.doc(uid).get();
      _actorName = (d.data()?['name'] ?? 'بەڕێوەبەر').toString();
    } catch (_) {
      _actorName = 'بەڕێوەبەر';
    }
    _actorRole = 'بەڕێوەبەر';
  }

  static void _setActor(UserAccount a) {
    _actorName = a.name;
    _actorRole = a.role == 'patient' ? 'نەخۆش' : Catalog.nameOf(Catalog.staffRoles, a.staffRole, 'ku');
  }

  static Future<AuthOutcome> _loadSignedInUser(User user) async {
    final doc = await users.doc(user.uid).get();
    if (!doc.exists) {
      await _auth.signOut();
      return const AuthOutcome(AuthResult.notFound);
    }
    final account = UserAccount.fromMap(doc.id, doc.data()!);
    _setActor(account);
    if (account.blocked) {
      await _auth.signOut();
      return const AuthOutcome(AuthResult.blocked);
    }
    if (account.deleted) {
      await _auth.signOut();
      return const AuthOutcome(AuthResult.notFound);
    }
    if (account.role == 'staff') {
      if (account.status == 'approved') return AuthOutcome(AuthResult.staff, account: account);
      // چاوەڕوانی پەسەندکردن: لە ژوورەوە دەمێنێتەوە و شاشەی چاوەڕوانی دەبینێت
      return AuthOutcome(AuthResult.staffPending, account: account);
    }
    return AuthOutcome(AuthResult.ok, account: account);
  }

  static Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await adminSessions.doc(uid).delete(); // ئەگەر ئادمین بێت، دانیشتنەکەی دەسڕێتەوە
      } catch (_) {}
    }
    await _auth.signOut();
  }

  static Future<String?> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) return 'password_error';
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: password));
      return null;
    } on FirebaseAuthException catch (e) {
      final r = _authError(e);
      if (r == AuthResult.network) return 'network_error';
      if (r == AuthResult.tooManyAttempts) return 'too_many_attempts';
      return 'password_error';
    }
  }

  static Future<String?> changePassword(String currentPassword, String newPassword) async {
    final error = await reauthenticate(currentPassword);
    if (error != null) return error;
    try {
      await _auth.currentUser!.updatePassword(newPassword);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e) == AuthResult.network ? 'network_error' : 'error_label';
    }
  }

  // ---------------------------------------------------------------- پڕۆفایل
  static Future<void> updateProfile(UserAccount account) => users.doc(account.uid).update(account.editableFields());

  static Future<String?> deleteOwnAccount(String password) async {
    final error = await reauthenticate(password);
    if (error != null) return error;
    final user = _auth.currentUser!;
    try {
      final me = (await users.doc(user.uid).get()).data() ?? {};
      final phone = (me['phone'] ?? '').toString();
      final email = (me['email'] ?? '').toString().toLowerCase();
      final until = Timestamp.fromDate(DateTime.now().add(const Duration(hours: cooldownHours)));
      await activity('سڕینەوەی ئەکاونت', '${me['name'] ?? ''} ($phone)');
      // بۆ ماوەی ٢٤ کاتژمێر هەمان ژمارە و ئیمەیڵ ناتوانرێت دووبارە تۆمار بکرێت
      final batch = _db.batch();
      if (phone.isNotEmpty) batch.set(cooldowns.doc('p_$phone'), {'uid': user.uid, 'until': until});
      if (email.isNotEmpty) {
        batch.set(cooldowns.doc('e_$email'), {'uid': user.uid, 'until': until});
        batch.delete(emailLogins.doc(email));
      }
      batch.update(users.doc(user.uid), {'deleted': true, 'deletedAt': FieldValue.serverTimestamp()});
      await batch.commit();
      await user.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e) == AuthResult.network ? 'network_error' : 'error_label';
    } on FirebaseException catch (e) {
      return e.code == 'unavailable' ? 'network_error' : 'error_label';
    }
  }

  // ---------------------------------------------------------------- بەڕێوەبەر: سڕینەوەی تەواو
  static Future<void> _deleteRefs(List<DocumentReference> refs) async {
    for (var i = 0; i < refs.length; i += 400) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        batch.delete(r);
      }
      await batch.commit();
    }
  }

  // فایلی سەردان لەگەڵ هەموو سەردان، حسابات، تاقیگە، پارەدان و هۆکارەکانی
  static Future<void> deleteCaseCompletely(String caseId, String patientName, {bool log = true}) async {
    final refs = <DocumentReference>[];
    for (final sub in ['visits', 'billing', 'lab', 'treatments', 'doses', 'labRequests', 'carePhotos', 'careAlerts', 'careQuestions', 'prescriptions']) {
      refs.addAll((await cases.doc(caseId).collection(sub).get()).docs.map((d) => d.reference));
    }
    refs.addAll((await payments.where('caseId', isEqualTo: caseId).get()).docs.map((d) => d.reference));
    refs.addAll((await lateNotes.where('caseId', isEqualTo: caseId).get()).docs.map((d) => d.reference));
    refs.add(cases.doc(caseId));
    await _deleteRefs(refs);
    if (log) await audit('سڕینەوەی فایلی سەردان', patientName, targetId: caseId);
  }

  static Future<void> deletePatientFile(String fileId, String patientName) async {
    await files.doc(fileId).delete();
    await audit('سڕینەوەی فایلی کەسی', patientName, targetId: fileId);
  }

  // ئایا ئەکاونتێکی تری چالاک بەم ژمارەیە هەیە؟ (بۆ نموونە خۆی سڕیویەتییەوە و دواتر دووبارە تۆماری کردووە)
  static Future<bool> _phoneInUse(String phone, {String exceptUid = ''}) async {
    final q = await users.where('phone', isEqualTo: phone).get();
    return q.docs.any((d) => d.id != exceptUid && d.data()['deleted'] != true);
  }

  // بەکارهێنەر (نەخۆش یان ستاف). withData: هەموو فایل و سەردانەکانی نەخۆشیش دەسڕدرێنەوە.
  // سڕینەوە باند نییە: هەمان ژمارە و ئیمەیڵ دەتوانێت دووبارە تۆمار بکات. (باند = blockUser)
  static Future<void> deleteUserCompletely(UserAccount u, {bool withData = false}) async {
    // یەکەم هەنگاو ژمارەکە ئازاد دەکات: ئەگەر یاساکان ڕێگە نەدەن، هیچ داتایەک نەسڕاوەتەوە
    final phone = AppStore.canonicalPhone(u.phone);
    if (phone.isNotEmpty && !await _phoneInUse(phone, exceptUid: u.uid)) {
      await phoneAccounts.doc(phone).set({'gen': FieldValue.increment(1), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    }
    if (withData) {
      for (final c in (await cases.where('patientUid', isEqualTo: u.uid).get()).docs) {
        await deleteCaseCompletely(c.id, u.name, log: false);
      }
      await _deleteRefs((await files.where('patientUid', isEqualTo: u.uid).get()).docs.map((d) => d.reference).toList());
      // چات، ڕەخنە و فریاکەوتنەکانی
      for (final c in (await _db.collection('conversations').where('patientUid', isEqualTo: u.uid).get()).docs) {
        final msgs = await c.reference.collection('messages').get();
        await _deleteRefs([...msgs.docs.map((d) => d.reference), c.reference]);
      }
      await _deleteRefs((await _db.collection('emergencies').where('patientUid', isEqualTo: u.uid).get()).docs.map((d) => d.reference).toList());
    }
    try {
      await _deleteRefs((await familyOf(u.uid).get()).docs.map((d) => d.reference).toList());
    } catch (_) {}
    final refs = <DocumentReference>[users.doc(u.uid)];
    final email = u.email.trim().toLowerCase();
    if (email.isNotEmpty && !email.contains('/')) {
      final login = await emailLogins.doc(email).get();
      if (login.data()?['uid'] == u.uid) refs.add(login.reference);
    }
    if (u.role == 'staff') {
      refs.addAll([
        reviews.doc(u.uid),
        adminCodes.doc(u.uid),
        adminSessions.doc(u.uid),
        adminPermissions.doc(u.uid),
        _db.collection('onDuty').doc(u.uid),
      ]);
    }
    await _deleteRefs(refs);
    await audit(withData ? _logDeleteAll : _logDeleteUser, '${u.name} (${u.phone})', targetId: u.uid);
  }

  static const String _logDeleteAll = 'سڕینەوەی بەکارهێنەر لەگەڵ هەموو داتاکەی';
  static const String _logDeleteUser = 'سڕینەوەی بەکارهێنەر';

  // ئەو ژمارانەی پێش ئەم گۆڕانکارییە سڕاونەتەوە هێشتا گیراون؛ یەک جار ئازاد دەکرێن
  static Future<void> freeOldDeletedPhones() async {
    try {
      final logs = await auditLogs.where('action', whereIn: [_logDeleteAll, _logDeleteUser]).get();
      final pattern = RegExp(r'\((07\d{9})\)\s*$');
      final phones = logs.docs
          .map((d) => pattern.firstMatch((d.data()['details'] ?? '').toString())?.group(1))
          .whereType<String>()
          .toSet();
      for (final p in phones) {
        if ((await phoneAccounts.doc(p).get()).exists || await _phoneInUse(p)) continue;
        await phoneAccounts.doc(p).set({'gen': 1, 'updatedAt': FieldValue.serverTimestamp()});
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------- ئەرشیف (هیچ ناسڕێتەوە؛ دەتوانرێت بگەڕێنرێتەوە)
  static Future<void> _setArchived(DocumentReference ref, bool on, String what, String name) async {
    await ref.update({'archived': on, 'archivedAt': on ? FieldValue.serverTimestamp() : FieldValue.delete()});
    await audit(on ? 'خستنە ئەرشیفی $what' : 'گەڕاندنەوەی $what لە ئەرشیف', name, targetId: ref.id);
  }

  static Future<void> archiveUser(UserAccount u, bool on) async {
    await _setArchived(users.doc(u.uid), on, 'بەکارهێنەر', '${u.name} (${u.phone})');
    if (on && u.role == 'staff') await _db.collection('onDuty').doc(u.uid).delete();
  }

  static Future<void> archiveCase(String id, String patientName, bool on) => _setArchived(cases.doc(id), on, 'فایلی سەردان', patientName);
  static Future<void> archiveFile(String id, String patientName, bool on) => _setArchived(files.doc(id), on, 'فایلی کەسی', patientName);
  static Future<void> archiveLabTest(String id, String name, bool on) => _setArchived(labTests.doc(id), on, 'فەحس', name);

  // ---------------------------------------------------------------- بلۆک = باندی ژمارە و ئیمەیڵ، تا بەڕێوەبەر خۆی لایدەبات
  static Future<void> blockUser(UserAccount u) async {
    final batch = _db.batch();
    final info = {'name': u.name, 'uid': u.uid, 'createdAt': FieldValue.serverTimestamp()};
    batch.set(blocked.doc(AppStore.canonicalPhone(u.phone)), info);
    final email = u.email.trim().toLowerCase();
    if (email.isNotEmpty && !email.contains('/')) batch.set(blockedEmails.doc(email), info);
    batch.update(users.doc(u.uid), {'blocked': true, 'blockedAt': FieldValue.serverTimestamp()});
    await batch.commit();
    await audit('بلۆککردن', '${u.name} (${u.phone})', targetId: u.uid);
  }

  static Future<void> unblockUser(UserAccount u) async {
    final batch = _db.batch();
    batch.delete(blocked.doc(AppStore.canonicalPhone(u.phone)));
    final email = u.email.trim().toLowerCase();
    if (email.isNotEmpty && !email.contains('/')) batch.delete(blockedEmails.doc(email));
    if (nameKey(u.name).isNotEmpty) batch.delete(blockedNames.doc(nameKey(u.name)));
    batch.update(users.doc(u.uid), {'blocked': false});
    await batch.commit();
    await audit('لابردنی بلۆک', '${u.name} (${u.phone})', targetId: u.uid);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamUsers() => users.snapshots();

  // بەڕێوەبەر ڕۆڵی پێشنیارکراو پشتڕاست دەکاتەوە یان دەیگۆڕێت
  static Future<void> approveStaff(String uid, String roleId, String name) async {
    final batch = _db.batch();
    batch.update(users.doc(uid), {'status': 'approved', 'staffRole': roleId, 'approvedAt': FieldValue.serverTimestamp()});
    batch.set(reviews.doc(uid), {'status': 'approved', 'staffRole': roleId}, SetOptions(merge: true));
    await batch.commit();
    await audit('پەسەندکردنی ستاف', '$name ← $roleId', targetId: uid);
    await notify(recipientUid: uid, title: 'ئەکاونتەکەت پەسەند کرا', body: 'ئێستا دەتوانیت بچیتە ژوورەوە');
  }

  static Future<void> changeStaffRole(String uid, String roleId, String name) async {
    await users.doc(uid).update({'staffRole': roleId});
    await audit('گۆڕینی ڕۆڵ', '$name ← $roleId', targetId: uid);
  }

  static Future<void> rejectStaff(String uid, String name) async {
    final batch = _db.batch();
    batch.delete(users.doc(uid));
    batch.set(reviews.doc(uid), {'status': 'rejected'}, SetOptions(merge: true));
    await batch.commit();
    await audit('ڕەتکردنەوەی ستاف', name, targetId: uid);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamPendingReviews() =>
      reviews.where('status', isEqualTo: 'pending').snapshots();

  // ---------------------------------------------------------------- فایلە کەسییەکانی نەخۆش
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamFilesOf(String uid) =>
      files.where('patientUid', isEqualTo: uid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAllFiles() =>
      files.orderBy('createdAt', descending: true).snapshots();

  static Future<void> addFile(UserAccount patient, String note, Uint8List? image, {String kind = 'note'}) => files.add({
        'patientUid': patient.uid,
        'kind': kind, // prescription | result | note
        'patientName': patient.name,
        'phone': patient.phone,
        'note': note,
        if (image != null) 'image': Blob(image),
        'hiddenByPatient': false,
        'createdAt': FieldValue.serverTimestamp(),
        'retainUntil': AppStore.retainUntilFromNow(),
      });

  // نەخۆش: هەڵوەشاندنەوە یان گۆڕینی کات — تەنها پێش ئەوەی بەڕێوەبەر ستاف بنێرێت
  static Future<void> cancelMyRequest(String caseId, String patientName) async {
    await cases.doc(caseId).update({
      'status': CaseStatus.closed,
      'cancelledByPatient': true,
      'cancelledAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await activity('نەخۆش داواکارییەکەی هەڵوەشاندەوە', patientName, caseId: caseId);
    await notify(audience: 'managers', title: 'نەخۆش داواکارییەکەی هەڵوەشاندەوە', body: patientName, caseId: caseId);
  }

  static Future<void> changeMyRequestTime(String caseId, String patientName, DateTime date, int hour) async {
    await cases.doc(caseId).update({
      'requestedDate': Timestamp.fromDate(date),
      'requestedHour': hour,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await activity('نەخۆش کاتی داواکارییەکەی گۆڕی', patientName, caseId: caseId);
    await notify(audience: 'managers', title: 'نەخۆش کاتی داواکارییەکەی گۆڕی', body: patientName, caseId: caseId);
  }

  // ئەندامانی خێزانی نەخۆش (هەر یەکە دۆکیومێنتێکی جیا، بۆ ئەوەی وێنەی هەستیاری سنووری قەبارە تێنەپەڕێنێت)
  static CollectionReference<Map<String, dynamic>> familyOf(String uid) => users.doc(uid).collection('family');

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyPrescriptions(String uid) =>
      files.where('patientUid', isEqualTo: uid).where('kind', isEqualTo: 'prescription').snapshots();

  static Future<void> hideFile(String id) => files.doc(id).update({'hiddenByPatient': true});

  // ---------------------------------------------------------------- فایلی سەردان (cases)
  // نەخۆش داواکاری دەنێرێت (یەک یان چەند خزمەتگوزارییەک) ← فایلی سەردان خۆکارانە دروست دەبێت
  static Future<void> createCase({
    required UserAccount patient,
    required String type, // 'treatment' یان 'lab'
    required List<String> services, // ناوی کوردی بۆ بەڕێوەبەر و ستاف
    List<String> serviceIds = const [],
    List<String> labTestIds = const [],
    required String location,
    DateTime? requestedDate,
    int? requestedHour,
    Map<String, dynamic>? forMember, // داواکاری بۆ ئەندامێکی خێزان: {id, relation, name, age}
    Map<String, dynamic>? vipRequest, // پەرستاری چاودێری VIP: {startDay, days, hours?, startHour?, note}
  }) async {
    final self = forMember == null;
    final subjectName = self ? patient.name : (forMember['name'] ?? '').toString();
    final ref = await cases.add({
      'patientUid': patient.uid,
      'patientName': subjectName,
      'subjectKey': self ? 'self' : (forMember['id'] ?? '').toString(),
      'relation': self ? 'self' : (forMember['relation'] ?? '').toString(),
      if (!self) 'accountName': patient.name,
      'phone': patient.phone,
      'age': self ? patient.age : (forMember['age'] ?? '').toString(),
      'gender': self ? patient.gender : '',
      'bloodGroup': self ? patient.bloodGroup : '',
      'chronicDiseases': self ? patient.chronicDiseases : ((forMember['chronicDiseases'] as List?) ?? const <String>[]),
      if (self && patient.allergies.isNotEmpty) 'allergies': patient.allergies,
      if (!self && forMember['allergies'] is Map) 'allergies': forMember['allergies'],
      'address': self ? patient.address : '',
      'type': type,
      'service': '${type == 'lab' ? '🧪' : type == 'vip' ? '⭐' : '💉'} ${services.join('، ')}',
      if (vipRequest != null) 'vipRequest': vipRequest,
      'services': services,
      'serviceIds': serviceIds,
      if (type == 'lab') 'labTests': services,
      if (type == 'lab') 'labTestIds': labTestIds,
      if (type == 'lab') 'labStatus': LabStatus.requested,
      'location': location,
      if (requestedDate != null) 'requestedDate': Timestamp.fromDate(requestedDate),
      if (requestedHour != null) 'requestedHour': requestedHour,
      'status': CaseStatus.newCase,
      'assignedStaffUid': '',
      'assignedStaffName': '',
      'currentVisitId': '',
      'labStaffUid': '',
      'visitCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    final who = self ? patient.name : '$subjectName (${patient.name})';
    await activity('ناردنی داواکاری نوێ', '$who: ${services.join('، ')}', caseId: ref.id);
    await notify(audience: 'managers', title: 'داواکاری نوێی نەخۆش', body: '$who: ${services.join('، ')}', caseId: ref.id);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAllCases() =>
      cases.orderBy('createdAt', descending: true).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamCasesOfPatient(String uid) =>
      cases.where('patientUid', isEqualTo: uid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamCasesAssignedTo(String staffUid) =>
      cases.where('assignedStaffUid', isEqualTo: staffUid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamLabCasesOf(String staffUid) =>
      cases.where('labStaffUid', isEqualTo: staffUid).snapshots();

  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamCase(String id) => cases.doc(id).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamVisits(String caseId) =>
      visitsOf(caseId).orderBy('dayNumber').snapshots();

  // مێژووی ٢ ڕۆژی کۆتایی نەخۆش (لە فایلەکانی تری)، بۆ ئەوەی لە کاتی ناردندا بۆ پەرستار کۆپی بکرێت
  static Future<List<Map<String, dynamic>>> recentHistoryOf(String patientUid, String exceptCaseId) async {
    final since = DateTime.now().subtract(const Duration(hours: staffHistoryHours));
    final snap = await cases.where('patientUid', isEqualTo: patientUid).get();
    final result = <Map<String, dynamic>>[];
    for (final d in snap.docs) {
      if (d.id == exceptCaseId) continue;
      final c = d.data();
      final last = c['lastVisitAt'];
      if (last is! Timestamp || last.toDate().isBefore(since)) continue;
      result.add({
        'date': last,
        'service': c['service'] ?? '',
        if (c['lastVitals'] != null) 'vitals': c['lastVitals'],
        if (c['medications'] != null) 'medications': c['medications'],
        if (c['followUp'] != null) 'followUp': c['followUp'],
      });
    }
    return result;
  }

  // بەڕێوەبەر: ناردنی سەردان بۆ ستافێکی دیاریکراو. ستاف ٢٠ خولەکی هەیە بۆ وەڵامدانەوە.
  static Future<void> dispatchVisit({
    required String caseId,
    required int visitCount,
    required UserAccount staff,
    required String staffRoleName,
    required List<Map<String, dynamic>> history,
    required String patientName,
    DateTime? appointmentAt,
    bool emergency = false,
  }) async {
    final visitRef = visitsOf(caseId).doc();
    final batch = _db.batch();
    batch.set(visitRef, {
      'staffUid': staff.uid,
      'staffName': staff.name,
      'staffRole': staffRoleName,
      'staffRoleId': staff.staffRole,
      'dayNumber': visitCount + 1,
      'status': 'open',
      'stage': VisitStage.sent,
      'response': VisitResponse.pending,
      'respondBy': _inMinutes(responseMinutes),
      'note': '',
      'dispatchedAt': FieldValue.serverTimestamp(),
      if (appointmentAt != null) 'appointmentAt': Timestamp.fromDate(appointmentAt),
      if (emergency) 'emergency': true, // +کرێی فریاکەوتن
    });
    batch.update(cases.doc(caseId), {
      'status': CaseStatus.assigned,
      'assignedStaffUid': staff.uid,
      'assignedStaffName': staff.name,
      'assignedStaffRole': staff.staffRole,
      'currentVisitId': visitRef.id,
      'history': history, // ئەو مێژووەی بەڕێوەبەر ڕێگەی داوە ستاف ببینێت
      // یاسای ٢ کاتژمێر: فایلەکە ٢ کاتژمێر پێش کاتی سەردان بۆ ستاف دەکرێتەوە
      'appointmentAt': appointmentAt != null ? Timestamp.fromDate(appointmentAt) : FieldValue.delete(),
      // خشتەی فایلی چالاک: ئەم کاتە نێردرا
      if (appointmentAt != null) 'careDispatched': FieldValue.arrayUnion([CareService.slotKey(appointmentAt)]),
      'staffViewFrom': appointmentAt != null
          ? Timestamp.fromDate(appointmentAt.subtract(const Duration(hours: staffOpenHoursBefore)))
          : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    // مێژووی نەخۆش: ستاف لە کاتی سەرداندا (لە ٢ کاتژمێر پێشەوە) فایلە کۆنەکانی ئەو نەخۆشە دەبینێت
    try {
      final c = (await cases.doc(caseId).get()).data() ?? const {};
      await CareService.grantStaffHistory((c['patientUid'] ?? '').toString(), staff.uid,
          appointmentAt != null ? appointmentAt.subtract(const Duration(hours: staffOpenHoursBefore)) : DateTime.now());
    } catch (_) {}
    await audit('ناردنی سەردان', '$patientName ← ${staff.name}', targetId: caseId);
    await notify(
      recipientUid: staff.uid,
      title: 'داواکاری نوێ بۆ تۆ',
      body: '$patientName — تکایە لە ماوەی $responseMinutes خولەکدا وەڵام بدەرەوە'
          '${appointmentAt != null ? ' · کاتی سەردان: ${AppStore.formatDate(appointmentAt)}' : ''}',
      caseId: caseId,
    );
  }

  static Map<String, dynamic> _resetAssignment(int visitCount) => {
        'status': visitCount == 0 ? CaseStatus.newCase : CaseStatus.followUp,
        'assignedStaffUid': '',
        'assignedStaffName': '',
        'currentVisitId': '',
        'updatedAt': FieldValue.serverTimestamp(),
      };

  // ستاف: قبوڵکردن (ئێستا ئامادەم یان کاتێکی داهاتوو) یان ڕەتکردنەوە
  static Future<void> respondToVisit({
    required String caseId,
    required String visitId,
    required int visitCount,
    required bool accept,
    bool readyNow = true,
    DateTime? readyAt,
    required String staffName,
    required String patientName,
    double? startLat, // شوێنی پەرستار کاتی قبوڵکردن (بۆ کرێی ڕێگا)
    double? startLng,
  }) async {
    String patientUid = '';
    if (!accept) {
      try {
        patientUid = ((await cases.doc(caseId).get()).data()?['patientUid'] ?? '').toString();
      } catch (_) {}
    }
    final batch = _db.batch();
    if (accept) {
      // نەخۆش دەبینێت: «پەرستار لە ڕێگایە» (تەنها ناو، بێ وێنە)
      batch.update(cases.doc(caseId), {
        'acceptedVisitId': visitId,
        'acceptedAt': FieldValue.serverTimestamp(),
        'readyNow': readyNow,
        'readyAt': (!readyNow && readyAt != null) ? Timestamp.fromDate(readyAt) : null,
      });
      batch.update(visitsOf(caseId).doc(visitId), {
        'response': VisitResponse.accepted,
        'stage': VisitStage.accepted,
        'readyNow': readyNow,
        if (!readyNow && readyAt != null) 'readyAt': Timestamp.fromDate(readyAt),
        'respondedAt': FieldValue.serverTimestamp(),
      });
    } else {
      batch.update(visitsOf(caseId).doc(visitId), {
        'response': VisitResponse.rejected,
        'stage': VisitStage.closed,
        'status': 'cancelled',
        'respondedAt': FieldValue.serverTimestamp(),
      });
      batch.update(cases.doc(caseId), _resetAssignment(visitCount));
    }
    await batch.commit();
    // شوێنی پەرستار بۆ کرێی ڕێگا: جیا دەنووسرێت، بۆ ئەوەی قبوڵکردن هەرگیز تێک نەچێت
    if (accept && startLat != null && startLng != null) {
      try {
        await visitsOf(caseId).doc(visitId).update({'startLat': startLat, 'startLng': startLng});
      } catch (_) {}
    }
    if (!accept) await CareService.revokeStaffHistory(patientUid, currentUid ?? '');
    await activity(accept ? 'قبوڵکردنی سەردان' : 'ڕەتکردنەوەی سەردان', patientName, caseId: caseId);
    await notify(
      audience: 'managers',
      title: accept ? 'ستاف داواکارییەکەی قبوڵ کرد' : 'ستاف داواکارییەکەی ڕەتکردەوە',
      body: '$staffName — $patientName${accept ? (readyNow ? ' (ئێستا ئامادەیە)' : ' (کاتێکی داهاتوو)') : ''}',
      caseId: caseId,
    );
  }

  // یاسای ٢٠ خولەک: ئەگەر ستاف لە کاتی خۆیدا وەڵامی نەدایەوە، بە خۆکار ڕەت دەکرێتەوە.
  // ⚠️ نموونە: لە ئێستادا کاتێک بەڕێوەبەر فایلەکە دەکاتەوە جێبەجێ دەکرێت.
  static Future<void> autoRejectIfExpired({
    required String caseId,
    required String visitId,
    required Map<String, dynamic> visit,
    required int visitCount,
  }) async {
    final respondBy = visit['respondBy'];
    if (visit['response'] != VisitResponse.pending || respondBy is! Timestamp) return;
    if (DateTime.now().isBefore(respondBy.toDate())) return;
    final batch = _db.batch();
    batch.update(visitsOf(caseId).doc(visitId), {
      'response': VisitResponse.autoRejected,
      'stage': VisitStage.closed,
      'status': 'cancelled',
      'respondedAt': FieldValue.serverTimestamp(),
    });
    batch.update(cases.doc(caseId), _resetAssignment(visitCount));
    await batch.commit();
    try {
      final c = (await cases.doc(caseId).get()).data() ?? const {};
      await CareService.revokeStaffHistory((c['patientUid'] ?? '').toString(), (visit['staffUid'] ?? '').toString());
    } catch (_) {}
    await notify(
      audience: 'managers',
      title: 'ڕەتکردنەوەی خۆکار (٢٠ خولەک)',
      body: '${visit['staffName']} لە ماوەی $responseMinutes خولەکدا وەڵامی نەدایەوە',
      caseId: caseId,
    );
  }

  // ستاف: کردنەوەی فایل = دەستپێکردنی سەردان
  static Future<void> startVisit(String caseId, String visitId) async {
    await visitsOf(caseId).doc(visitId).update({
      'stage': VisitStage.working,
      'openedAt': FieldValue.serverTimestamp(),
    });
    await activity('دەستپێکردنی سەردان (کردنەوەی فایل)', '', caseId: caseId);
  }

  // ستاف: پاشەکەوتکردنی کارەکان (پێوانەکان، کردارەکان، دەرمان، تێبینی، وێنە، پشکنینەکان)
  static Future<void> saveVisitWork(String caseId, String visitId, Map<String, dynamic> work, {bool log = false}) async {
    await visitsOf(caseId).doc(visitId).update(work);
    if (log) await activity('پاشەکەوتکردنی کاری سەردان', '', caseId: caseId);
  }

  // ستاف: چوونە قۆناغی پارەدان؛ لێرەوە یاسای ١٥ خولەک دەست پێدەکات
  static Future<void> enterPaymentStage(String caseId, String visitId, Map<String, dynamic> work, {String patientName = ''}) async {
    await visitsOf(caseId).doc(visitId).update({
      ...work,
      'stage': VisitStage.payment,
      'closeRequestedAt': FieldValue.serverTimestamp(),
    });
    await activity('تەواوبوونی کار ← قۆناغی پارەدان', patientName, caseId: caseId);
  }

  // واسڵ: دوای وەرگرتنی پارە؛ لێرەوە یاسای ١٥ خولەک دەست پێدەکات
  static Future<Timestamp> issueReceipt(String caseId, String visitId, Map<String, dynamic> bill, Map<String, dynamic> visitData) async {
    final deadline = visitData['closeDeadline'] is Timestamp ? visitData['closeDeadline'] as Timestamp : _inMinutes(closeMinutes);
    await saveBilling(caseId, visitId, bill, visitData);
    await visitsOf(caseId).doc(visitId).update({'closeDeadline': deadline});
    await activity('دەرکردنی واسڵ ${bill['receiptNo'] ?? ''}',
        '${bill['patientName'] ?? ''} — کۆ: ${billingTotal(bill).toStringAsFixed(0)} · وەرگیراو: ${((bill['received'] as num?) ?? 0).toStringAsFixed(0)} دینار',
        caseId: caseId);
    return deadline;
  }

  // ستاف: نووسینی هۆکاری دانەخستن بۆ سەردانی داخراوی خۆکار
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMyPendingLateNotes(String staffUid) =>
      lateNotes.where('staffUid', isEqualTo: staffUid).where('reason', isEqualTo: '').snapshots();

  static Future<void> answerLateNote(String visitId, String reason, String patientName) async {
    await lateNotes.doc(visitId).update({'reason': reason, 'answeredAt': FieldValue.serverTimestamp()});
    await activity('هۆکاری دانەخستنی فایل', '$patientName: $reason');
  }

  // ---------------------------------------------------------------- حسابات
  static Future<Map<String, num>> loadServicePrices() async {
    try {
      final q = await servicePrices.get();
      return {for (final d in q.docs) d.id: (d.data()['price'] as num?) ?? 0};
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, num>> loadLabPrices() async {
    try {
      final q = await labPrices.get();
      return {for (final d in q.docs) d.id: (d.data()['price'] as num?) ?? 0};
    } catch (_) {
      return {};
    }
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamServicePrices() => servicePrices.snapshots();

  static Future<void> setServicePrice(String catalogId, num price) => servicePrices.doc(catalogId).set({'price': price});

  static Future<Map<String, dynamic>?> loadBilling(String caseId, String visitId) async {
    try {
      return (await billingOf(caseId).doc(visitId).get()).data();
    } catch (_) {
      return null;
    }
  }

  static num billingTotal(Map<String, dynamic> bill) =>
      ((bill['items'] as List?) ?? const []).fold<num>(0, (sum, i) => sum + ((i is Map ? i['amount'] as num? : null) ?? 0));

  static Future<void> saveBilling(String caseId, String visitId, Map<String, dynamic> bill, Map<String, dynamic> visitData) =>
      billingOf(caseId).doc(visitId).set({
        ...bill,
        'total': billingTotal(bill),
        'staffUid': visitData['staffUid'] ?? currentUid,
        'staffName': visitData['staffName'] ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  // ژمارەی واسڵ: VT-ساڵمانگڕۆژ-کاتژمێرخولەک-ژمارەی هەڕەمەکی
  static String newReceiptNo() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final rnd = (n.microsecondsSinceEpoch % 1000).toString().padLeft(3, '0');
    return 'VT-${n.year % 100}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}$rnd';
  }

  // یاسای ١٥ خولەک: ئەگەر لە قۆناغی پارەداندا لە کاتی خۆیدا دانەخرا، بە خۆکار دادەخرێت
  static Future<bool> autoCloseIfExpired({
    required String caseId,
    required Map<String, dynamic> caseData,
    required String visitId,
    required Map<String, dynamic> visitData,
  }) async {
    final deadline = visitData['closeDeadline'];
    if (visitData['status'] != 'open' || visitData['stage'] != VisitStage.payment || deadline is! Timestamp) return false;
    if (DateTime.now().isBefore(deadline.toDate())) return false;
    final bill = await loadBilling(caseId, visitId);
    final fu = caseData['followUp'];
    await closeVisit(
      caseId: caseId,
      visitId: visitId,
      caseData: caseData,
      visitData: visitData,
      billing: bill,
      note: (visitData['note'] ?? '').toString(),
      followUp: fu is Map ? Map<String, dynamic>.from(fu) : null,
      lateReason: 'داخستنی خۆکار: لە ماوەی $closeMinutes خولەکدا دوای واسڵ دانەخرا',
      autoClosed: true,
    );
    try {
      await lateNotes.doc(visitId).set({
        'staffUid': visitData['staffUid'] ?? '',
        'staffName': visitData['staffName'] ?? '',
        'caseId': caseId,
        'visitId': visitId,
        'patientName': caseData['patientName'] ?? '',
        'reason': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
    await activity('داخستنی خۆکاری فایل (١٥ خولەک دوای واسڵ)', '${caseData['patientName'] ?? ''} — ستاف: ${visitData['staffName'] ?? ''}', caseId: caseId);
    return true;
  }

  // پشکنینی هەموو سەردانە کراوەکان (بەڕێوەبەر: هەموو؛ ستاف: هی خۆی)
  static Future<void> sweepExpiredVisits({String? staffUid}) async {
    try {
      final q = staffUid == null
          ? await cases.where('currentVisitId', isNotEqualTo: '').get()
          : await cases.where('assignedStaffUid', isEqualTo: staffUid).get();
      for (final c in q.docs) {
        final vid = (c.data()['currentVisitId'] ?? '').toString();
        if (vid.isEmpty) continue;
        final v = await visitsOf(c.id).doc(vid).get();
        if (!v.exists) continue;
        try {
          await autoCloseIfExpired(caseId: c.id, caseData: c.data(), visitId: vid, visitData: v.data()!);
        } catch (_) {}
      }
    } catch (_) {}
  }

  // ستاف: داخستنی سەردان. دوای ئەمە فایلەکە لای ستاف دادەخرێت.
  static Future<void> closeVisit({
    required String caseId,
    required String visitId,
    required Map<String, dynamic> caseData,
    required Map<String, dynamic> visitData,
    required String note,
    Map<String, dynamic>? billing,
    Map<String, dynamic>? followUp,
    String lateReason = '',
    bool autoClosed = false,
    Map<String, dynamic>? carePlan, // داواکاری هێشتنەوەی فایل بە چالاکی
    bool closeActiveFile = false, // دوایین ڕۆژ: فایلی چالاک دادەخرێت
  }) async {
    final payment = billing ?? (visitData['payment'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final total = billing != null ? billingTotal(billing) : ((payment['total'] as num?) ?? 0);
    final received = (payment['received'] as num?) ?? 0;
    final staffUid = (visitData['staffUid'] ?? currentUid).toString();
    final meds = (visitData['medications'] as List?) ?? const [];
    final isLab = caseData['type'] == 'lab' && caseData['labStatus'] == LabStatus.requested;
    String? sampleCode;
    if (isLab) {
      try {
        sampleCode = (await _db.collection('labSamples').doc(caseId).get()).data()?['code']?.toString();
      } catch (_) {}
    }

    final batch = _db.batch();
    batch.update(visitsOf(caseId).doc(visitId), {
      'status': 'closed',
      'stage': VisitStage.closed,
      'note': note,
      'followUp': followUp,
      'closedAt': FieldValue.serverTimestamp(),
      'lateClose': lateReason.isNotEmpty,
      if (lateReason.isNotEmpty) 'lateReason': lateReason,
      if (autoClosed) 'autoClosed': true,
    });
    if (billing != null) {
      batch.set(billingOf(caseId).doc(visitId), {'closed': true, 'total': total, 'closedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    }
    batch.update(cases.doc(caseId), {
      'status': followUp == null ? CaseStatus.closed : CaseStatus.followUp,
      'followUp': followUp,
      if (carePlan != null) 'carePlan': carePlan,
      if (closeActiveFile && caseData['activeCare'] == true) ...{
        'activeCare': false,
        'careClosedAt': FieldValue.serverTimestamp(),
        if ((caseData['careDoctorAccessUid'] ?? '').toString().isNotEmpty)
          'doctorUntil': Timestamp.fromDate(DateTime.now().add(const Duration(hours: CareService.doctorHoursAfterClose))),
      },
      'assignedStaffUid': '',
      'assignedStaffName': '',
      'currentVisitId': '',
      'visitCount': FieldValue.increment(1),
      'lastVisitAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (visitData['vitals'] != null) 'lastVitals': visitData['vitals'],
      if (meds.isNotEmpty) 'medications': FieldValue.arrayUnion(meds),
      // ئەوەی نەخۆش دەیبینێت: تەنها کات، چارەسەر و دەرمان (نەک کردار و تێبینی)
      'patientTimeline': FieldValue.arrayUnion([
        {
          'at': Timestamp.now(),
          'service': caseData['service'] ?? '',
          'staffName': visitData['staffName'] ?? '',
          if (meds.isNotEmpty) 'medications': meds,
        }
      ]),
      // پەرستار داوا دەکات فایلەکە چالاک بمێنێت؛ بەڕێوەبەر ڕەزامەندی دەدات
      if (carePlan != null) 'followUpRequested': true,
      // تاقیگە: دوای وەرگرتنی خوێن، چاوەڕێی پەسەندی بەڕێوەبەر دەبێت
      if (isLab) 'labStatus': LabStatus.managerReview,
      if (sampleCode != null) 'labSampleCode': sampleCode,
      if (isLab && visitData['labTests'] != null) 'labTests': visitData['labTests'],
    });
    if (total > 0 || received > 0) {
      batch.set(payments.doc(), {
        'caseId': caseId,
        'visitId': visitId,
        'patientUid': caseData['patientUid'],
        'patientName': caseData['patientName'],
        'staffUid': staffUid,
        'staffName': visitData['staffName'],
        'service': caseData['service'],
        'items': payment['items'] ?? const [],
        'total': total,
        'received': received,
        'method': payment['method'] ?? 'cash',
        'receiptNo': payment['receiptNo'] ?? '',
        'note': payment['note'] ?? '',
        'autoClosed': autoClosed,
        'createdAt': FieldValue.serverTimestamp(),
        'retainUntil': AppStore.retainUntilFromNow(),
      });
    }
    await batch.commit();
    // دوای داخستن هەموو فایلە کۆنەکان دەگەڕێنەوە ئەرشیف (لای ستاف دادەخرێن)
    await CareService.revokeStaffHistory((caseData['patientUid'] ?? '').toString(), staffUid);
    if (!autoClosed) {
      await activity('داخستنی سەردان', '${caseData['patientName'] ?? ''}${lateReason.isNotEmpty ? ' (دواکەوتوو: $lateReason)' : ''}', caseId: caseId);
    }
    await notify(
      audience: 'managers',
      title: carePlan != null
          ? 'داواکاری هێشتنەوەی فایل بە چالاکی'
          : (lateReason.isNotEmpty ? 'سەردان بە دواکەوتن داخرا' : 'سەردان داخرا'),
      body: '${visitData['staffName']} — ${caseData['patientName']}${isLab ? ' · خوێن وەرگیرا، چاوەڕێی پەسەندکردنی تاقیگە' : ''}',
      caseId: caseId,
    );
  }

  // بەڕێوەبەر: هەڵوەشاندنەوەی سەردانێکی کراوە
  static Future<void> cancelVisit({required String caseId, required String visitId, required int visitCount}) async {
    final batch = _db.batch();
    batch.update(visitsOf(caseId).doc(visitId), {'status': 'cancelled', 'stage': VisitStage.closed, 'closedAt': FieldValue.serverTimestamp()});
    final c = (await cases.doc(caseId).get()).data() ?? const {};
    batch.update(cases.doc(caseId), _resetAssignment(visitCount));
    await batch.commit();
    await CareService.revokeStaffHistory((c['patientUid'] ?? '').toString(), (c['assignedStaffUid'] ?? '').toString());
    await audit('هەڵوەشاندنەوەی سەردان', caseId, targetId: caseId);
  }

  // بەڕێوەبەر: ڕەزامەندی بۆ هێشتنەوەی فایل بە چالاکی (چاودێری چەند ڕۆژە، وەک دوای عەمەلیات)
  static Future<void> setActiveCare(String caseId, bool active, {String patientName = ''}) async {
    await cases.doc(caseId).update({
      'activeCare': active,
      'followUpRequested': false,
      if (!active) 'patientCanView': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await activity(active ? 'فایل بە چالاکی هێڵرایەوە' : 'فایل لە چالاکی لابرا', patientName, caseId: caseId);
  }

  // بەڕێوەبەر: ئایا نەخۆش دەتوانێت ناوەڕۆکی فایلە چالاکەکەی ببینێت
  static Future<void> setPatientCanView(String caseId, bool canView, {String patientName = ''}) async {
    await cases.doc(caseId).update({'patientCanView': canView, 'updatedAt': FieldValue.serverTimestamp()});
    await activity(canView ? 'ڕێگەدان بە نەخۆش بۆ بینینی فایل' : 'قوفڵکردنی فایل لە نەخۆش', patientName, caseId: caseId);
  }

  static Future<void> closeCase(String caseId, {bool activeCare = false, bool hasDoctor = false}) async {
    await cases.doc(caseId).update({
      'status': CaseStatus.closed,
      'activeCare': false,
      'followUpRequested': false,
      if (activeCare) 'careClosedAt': FieldValue.serverTimestamp(),
      if (activeCare && hasDoctor)
        'doctorUntil': Timestamp.fromDate(DateTime.now().add(const Duration(hours: CareService.doctorHoursAfterClose))),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await audit('داخستنی کۆتایی فایل', caseId, targetId: caseId);
  }

  // ---------------------------------------------------------------- تاقیگە (workflow)
  static Future<void> approveForLab({required String caseId, required UserAccount labStaff, required String patientName}) async {
    await cases.doc(caseId).update({
      'labStatus': LabStatus.approvedForLab,
      'labStaffUid': labStaff.uid,
      'labStaffName': labStaff.name,
      'sentToLabAt': FieldValue.serverTimestamp(),
    });
    await audit('ناردن بۆ تاقیگە', '$patientName ← ${labStaff.name}', targetId: caseId);
    await notify(recipientUid: labStaff.uid, title: 'نموونەی نوێی تاقیگە', body: patientName, caseId: caseId);
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamLabResults(String caseId) => labResultsOf(caseId).snapshots();

  // ستافی تاقیگە ئەنجامەکان دەنووسێت
  static Future<void> submitLabResults({required String caseId, required Map<String, String> results, required String note, required String patientName}) async {
    final batch = _db.batch();
    batch.set(labResultsOf(caseId), {
      'results': results,
      'note': note,
      'enteredBy': currentUid,
      'enteredAt': FieldValue.serverTimestamp(),
    });
    batch.update(cases.doc(caseId), {'labStatus': LabStatus.resultsReceived, 'labResultsAt': FieldValue.serverTimestamp()});
    await batch.commit();
    await activity('نووسینی ئەنجامی تاقیگە', patientName, caseId: caseId);
    await notify(audience: 'managers', title: 'ئەنجامی تاقیگە گەڕایەوە', body: patientName, caseId: caseId);
  }

  static Future<void> approveLabResults(String caseId) async {
    await cases.doc(caseId).update({'labStatus': LabStatus.resultApproved, 'resultApprovedAt': FieldValue.serverTimestamp()});
    await audit('پەسەندکردنی ئەنجامی تاقیگە', caseId, targetId: caseId);
  }

  static Future<void> releaseLabResults({required String caseId, required String patientUid}) async {
    await cases.doc(caseId).update({'labStatus': LabStatus.released, 'releasedAt': FieldValue.serverTimestamp()});
    await audit('بڵاوکردنەوەی ئەنجام بۆ نەخۆش', caseId, targetId: caseId);
    await notify(recipientUid: patientUid, title: 'lab_results_ready', body: '', caseId: caseId);
  }

  // ---------------------------------------------------------------- ڕاپۆرت
  static Future<QuerySnapshot<Map<String, dynamic>>> casesSince(DateTime since) =>
      cases.where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since)).get();

  static Future<QuerySnapshot<Map<String, dynamic>>> paymentsSince(DateTime since) =>
      payments.where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since)).get();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamAuditLogs() =>
      auditLogs.orderBy('createdAt', descending: true).limit(200).snapshots();

  // ---------------------------------------------------------------- سڕینەوەی دوای ٣ ساڵ
  static Future<int> purgeExpired() async {
    final now = Timestamp.now();
    final expiredFiles = await files.where('retainUntil', isLessThan: now).get();
    final expiredCases = await cases.where('retainUntil', isLessThan: now).get();
    final expiredPayments = await payments.where('retainUntil', isLessThan: now).get();
    final refs = <DocumentReference>[
      ...expiredFiles.docs.map((d) => d.reference),
      ...expiredPayments.docs.map((d) => d.reference),
    ];
    for (final c in expiredCases.docs) {
      final visits = await visitsOf(c.id).get();
      refs.addAll(visits.docs.map((v) => v.reference));
      refs.add(labResultsOf(c.id));
      refs.add(c.reference);
    }
    for (var i = 0; i < refs.length; i += 400) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        batch.delete(r);
      }
      await batch.commit();
    }
    final count = expiredFiles.docs.length + expiredCases.docs.length + expiredPayments.docs.length;
    await audit('سڕینەوەی فایلە بەسەرچووەکان', '$count');
    return count;
  }

  // ---------------------------------------------------------------- تاقیگە (فەحس و نرخ)
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamLabTests() => labTests.orderBy('name').snapshots();
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamLabPrices() => labPrices.snapshots();

  static Future<void> addLabTest(String name, double price) async {
    final ref = labTests.doc();
    final batch = _db.batch();
    batch.set(ref, {'name': name});
    batch.set(labPrices.doc(ref.id), {'price': price});
    await batch.commit();
    await audit('زیادکردنی فەحس', '$name — ${price.toStringAsFixed(0)}', targetId: ref.id);
  }

  static Future<void> updateLabPrice(String id, String name, double price) async {
    await labPrices.doc(id).set({'price': price});
    await audit('گۆڕینی نرخی فەحس', '$name — ${price.toStringAsFixed(0)}', targetId: id);
  }

  static Future<void> deleteLabTest(String id, String name) async {
    final batch = _db.batch();
    batch.delete(labTests.doc(id));
    batch.delete(labPrices.doc(id));
    await batch.commit();
    await audit('سڕینەوەی فەحس', name, targetId: id);
  }

  // ---------------------------------------------------------------- دەسەڵاتی ئەدمین
  static Stream<DocumentSnapshot<Map<String, dynamic>>> streamPermissions(String uid) => adminPermissions.doc(uid).snapshots();

  static Future<Map<String, dynamic>> getPermissions(String uid) async {
    try {
      final d = await adminPermissions.doc(uid).get();
      return d.data() ?? {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> setPermission({
    required String uid,
    required String staffName,
    required String field,
    required bool value,
    required String details,
  }) async {
    await adminPermissions.doc(uid).set({field: value}, SetOptions(merge: true));
    await audit('گۆڕینی دەسەڵات', '$staffName: $details', targetId: uid);
  }
}
