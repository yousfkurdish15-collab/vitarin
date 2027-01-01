import 'dart:math';
// accounts_service.dart
// بەشی حسابات (بڕیاری خاوەن پڕۆژە ٢٠٢٦-١٢-٢٨):
//   • قەرز نییە: هەموو سەردانێک بە تەواوی واسڵ دەکرێت، تەنها کاش
//   • داشکاندن تەنها لای بەڕێوەبەر، دوای داخستنی فایل (payments.discount)
//   • پارەی لای ستاف = کۆی واسڵەکانی (دوای داشکاندن) − ئەوەی ڕادەستی کردووە (cashMoves)
//     سەری مانگ ستاف هەمووی ڕادەستی بەڕێوەبەر یان ئادمینێک (canCash) دەکات ← حسابی سفر دەبێتەوە
//     ئادمین پارەکە دەگوازێتەوە حسابی خۆی و دواتر ڕادەستی بەڕێوەبەری دەکات
//   • حەقی ستاف بە ڕێژەی سەدی لە واسڵەکانی (ئادمین نا)؛ پاداشت و بڕین؛ داخستنی مانگ ← پسوولەی مووچە
//   • خەرجییەکان، ڕاپۆرتی مانگانە (خۆکار سەری مانگ) و ساڵانە (خۆکار سەری ساڵ)

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_store.dart';
import 'catalog.dart';
import 'firebase_service.dart';

String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
DateTime monthStart(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]));
}

String prevMonthKey(String key) {
  final s = monthStart(key);
  return monthKey(DateTime(s.year, s.month - 1));
}

String nextMonthKey(String key) {
  final s = monthStart(key);
  return monthKey(DateTime(s.year, s.month + 1));
}

num paymentNet(Map<String, dynamic> p) => ((p['total'] as num?) ?? 0) - ((p['discount'] as num?) ?? 0);

// پارەی فەحسی تاقیگە لە واسڵەکەدا (بۆ ستاف حیساب ناکرێت)
num paymentLab(Map<String, dynamic> p) => ((p['items'] as List?) ?? const [])
    .whereType<Map>()
    .where((i) => i['source'] == 'lab')
    .fold<num>(0, (s, i) => s + ((i['amount'] as num?) ?? 0));

// پارەی چاودێری VIP لە واسڵەکەدا (حەقی پەرستار بەپێی کاتژمێرەکانی خۆیەتی، لە vipWork)
num paymentVip(Map<String, dynamic> p) => ((p['items'] as List?) ?? const [])
    .whereType<Map>()
    .where((i) => i['source'] == 'vip')
    .fold<num>(0, (s, i) => s + ((i['amount'] as num?) ?? 0));

// بنەمای حەقی ستاف: واسڵ بێ پارەی فەحس و VIP، دوای داشکاندن
num paymentBase(Map<String, dynamic> p) {
  final b = paymentNet(p) - paymentLab(p) - paymentVip(p);
  return b < 0 ? 0 : b;
}
DateTime? tsDate(dynamic t) => t is Timestamp ? t.toDate() : null;

class StaffMonth {
  int visits = 0;
  num income = 0; // کۆی واسڵەکان دوای داشکاندن
  num base = 0; // بێ پارەی فەحس (بنەمای حەق)
  num discounts = 0;
  num vip = 0; // پارەی VIP کە وەریگرتووە (بۆ ئەپەکە و پەرستارەکانی شەفت)
}

class AccountsService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String managerId = 'manager';

  static CollectionReference<Map<String, dynamic>> get payments => FirebaseService.payments;
  static CollectionReference<Map<String, dynamic>> get moves => _db.collection('cashMoves');
  static CollectionReference<Map<String, dynamic>> get receivers => _db.collection('cashReceivers');
  static CollectionReference<Map<String, dynamic>> get staffPay => _db.collection('staffPay');
  static CollectionReference<Map<String, dynamic>> get adjustments => _db.collection('staffAdjust');
  static CollectionReference<Map<String, dynamic>> get payroll => _db.collection('payroll');
  static CollectionReference<Map<String, dynamic>> get expenses => _db.collection('expenses');
  static CollectionReference<Map<String, dynamic>> get monthly => _db.collection('monthlyReports');
  static CollectionReference<Map<String, dynamic>> get yearly => _db.collection('yearlyReports');
  static DocumentReference<Map<String, dynamic>> get settings => _db.collection('payConfig').doc('roles'); // تەنها ستاف و بەڕێوەبەر

  // ---------------------------------------------------------------- ڕێژەی سەدی
  // بڕیاری خاوەن پڕۆژە: پەرستار ٣٠٪، دکتۆر ٤٠٪؛ تاقیگە دواتر (لەگەڵ تاقیگەکە ڕێک دەکەون)
  static const Map<String, num> defaultPercents = {
    Catalog.roleNurse: 30,
    'role_resident': 40,
  };

  static Future<Map<String, num>> rolePercents() async {
    final d = (await settings.get()).data();
    final m = d?['payPercent'];
    return {
      ...defaultPercents,
      if (m is Map) for (final e in m.entries) e.key.toString(): (e.value as num?) ?? 0,
    };
  }

  // ---------------------------------------------------------------- کرێی ڕێگا (بڕیاری خاوەن ٢٠٢٦-١٢-٢٩)
  // لە شوێنی پەرستار (کاتی قبوڵکردن) تا شوێنی نەخۆش؛ تەنها ناو شار
  static const defaultTravelTiers = [
    {'km': 3, 'price': 8000},
    {'km': 6, 'price': 13000},
    {'km': 10, 'price': 16000},
    {'km': 15, 'price': 20000},
  ];
  static const defaultNightExtra = 2000; // ١١ی شەو تا ٧ی بەیانی
  static const defaultEmergencyExtra = 3000;

  static Future<Map<String, dynamic>> travelConfig() async {
    final d = (await settings.get()).data() ?? const {};
    final t = d['travel'] is Map ? Map<String, dynamic>.from(d['travel'] as Map) : <String, dynamic>{};
    final tiers = ((t['tiers'] as List?) ?? defaultTravelTiers).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      ..sort((a, b) => ((a['km'] as num?) ?? 0).compareTo((b['km'] as num?) ?? 0));
    return {
      'tiers': tiers,
      'night': (t['night'] as num?) ?? defaultNightExtra,
      'emergency': (t['emergency'] as num?) ?? defaultEmergencyExtra,
    };
  }

  static Future<void> setTravelConfig(List<Map<String, dynamic>> tiers, num night, num emergency) async {
    await settings.set({
      'travel': {'tiers': tiers, 'night': night, 'emergency': emergency}
    }, SetOptions(merge: true));
    await FirebaseService.audit('نرخی کرێی ڕێگا',
        '${tiers.map((t) => '≤${t['km']}کم: ${t['price']}').join('، ')} · شەو +$night · فریاکەوتن +$emergency');
  }

  static bool isNight(DateTime t) => t.hour >= 23 || t.hour < 7;

  // دووری ڕاستەوخۆ (کیلۆمەتر)
  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * pi / 180;
    final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
    final a = sin(dLat / 2) * sin(dLat / 2) + cos(rad(lat1)) * cos(rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  static (double, double)? parseLatLng(String s) {
    final m = RegExp(r'(-?\d{1,3}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)').firstMatch(s);
    if (m == null) return null;
    return (double.parse(m.group(1)!), double.parse(m.group(2)!));
  }

  // نرخی پلە بەپێی کیلۆمەتر؛ زیاتر لە دوایین پلە ← دوایین نرخ (دەرەوەی شار نییە)
  static num tierPrice(List<Map<String, dynamic>> tiers, double km) {
    for (final t in tiers) {
      if (km <= ((t['km'] as num?) ?? 0)) return (t['price'] as num?) ?? 0;
    }
    return tiers.isEmpty ? 0 : ((tiers.last['price'] as num?) ?? 0);
  }

  static Future<num> sampleFee() async => ((await settings.get()).data()?['sampleFee'] as num?) ?? 0;
  static Future<void> setSampleFee(num v) async {
    await settings.set({'sampleFee': v}, SetOptions(merge: true));
    await FirebaseService.audit('نرخی سەحب', '$v د');
  }

  static Future<void> setRolePercent(String role, num v) async {
    await settings.set({'payPercent': {role: v}}, SetOptions(merge: true));
    await FirebaseService.audit('گۆڕینی ڕێژەی حەقی ستاف', '$role: $v%');
  }

  // ڕێژەی ستافێک: تایبەت بە خۆی، ئەگەر نا هی ڕۆڵەکەی
  static Future<num> percentOf(String uid, String role) async {
    try {
      final own = (await staffPay.doc(uid).get()).data()?['percent'];
      if (own is num) return own;
    } catch (_) {}
    try {
      return (await rolePercents())[role] ?? 0;
    } catch (_) {
      return defaultPercents[role] ?? 0;
    }
  }

  static Future<void> setStaffPercent(String uid, String name, num? v) async {
    if (v == null) {
      await staffPay.doc(uid).delete();
    } else {
      await staffPay.doc(uid).set({'percent': v, 'name': name, 'updatedAt': FieldValue.serverTimestamp()});
    }
    await FirebaseService.audit('گۆڕینی ڕێژەی حەقی ستاف', '$name: ${v == null ? 'هی ڕۆڵەکەی' : '$v%'}', targetId: uid);
  }

  // ---------------------------------------------------------------- واسڵەکان
  static Future<List<Map<String, dynamic>>> paymentsOfStaff(String uid) async {
    final q = await payments.where('staffUid', isEqualTo: uid).get();
    return q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  static Future<List<Map<String, dynamic>>> paymentsBetween(DateTime from, DateTime to) async {
    final q = await payments
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .where('createdAt', isLessThan: Timestamp.fromDate(to))
        .get();
    return q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  static Future<List<Map<String, dynamic>>> allPayments() async {
    final q = await payments.get();
    return q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  static bool inMonth(Map<String, dynamic> p, String key, [String field = 'createdAt']) {
    final d = tsDate(p[field]);
    return d != null && monthKey(d) == key;
  }

  static StaffMonth monthOf(List<Map<String, dynamic>> pays, String key) {
    final s = StaffMonth();
    for (final p in pays.where((p) => inMonth(p, key))) {
      s.visits++;
      s.income += paymentNet(p);
      s.base += paymentBase(p);
      s.vip += paymentVip(p);
      s.discounts += (p['discount'] as num?) ?? 0;
    }
    return s;
  }

  // بەڕێوەبەر: داشکاندن دوای داخستنی فایل (بۆ کەس و کاری ستاف یان خودی ستاف)
  static Future<void> setDiscount(Map<String, dynamic> p, num amount, String reason) async {
    final key = tsDate(p['createdAt']) == null ? '' : monthKey(tsDate(p['createdAt'])!);
    if (key.isNotEmpty && await isMonthClosed(key)) throw 'ئەم مانگە داخراوە';
    final total = (p['total'] as num?) ?? 0;
    if (amount < 0 || amount > total) throw 'بڕی داشکاندن هەڵەیە';
    await payments.doc(p['id'].toString()).update({
      'discount': amount,
      'discountReason': reason.trim(),
      'discountBy': 'بەڕێوەبەر',
      'discountAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.audit('داشکاندن',
        '${p['patientName'] ?? ''} · ${p['staffName'] ?? ''} · واسڵ ${p['receiptNo'] ?? ''}: ${total.toStringAsFixed(0)} − ${amount.toStringAsFixed(0)} ($reason)',
        targetId: (p['caseId'] ?? '').toString());
  }

  // ---------------------------------------------------------------- ڕادەستکردنی پارە
  static Future<List<Map<String, dynamic>>> movesFrom(String uid) async =>
      (await moves.where('fromUid', isEqualTo: uid).get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();

  static Future<List<Map<String, dynamic>>> movesTo(String uid) async =>
      (await moves.where('toUid', isEqualTo: uid).get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamRequestsTo(String uid) =>
      moves.where('toUid', isEqualTo: uid).where('status', isEqualTo: 'requested').snapshots();

  static Future<List<Map<String, dynamic>>> allMoves() async =>
      (await moves.get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();

  static num sumMoves(Iterable<Map<String, dynamic>> l, {String status = 'received'}) =>
      l.where((m) => m['status'] == status).fold<num>(0, (a, m) => a + ((m['amount'] as num?) ?? 0));

  // پارەی لای ستاف (واسڵ − ڕادەستکراو)
  static num staffBalance(List<Map<String, dynamic>> pays, List<Map<String, dynamic>> outMoves) =>
      pays.fold<num>(0, (a, p) => a + paymentNet(p)) - sumMoves(outMoves);

  // پارەی لای ئادمین (وەرگیراو لە ستاف − ڕادەستکراو بۆ بەڕێوەبەر)
  static num adminBalance(List<Map<String, dynamic>> inMoves, List<Map<String, dynamic>> outMoves) =>
      sumMoves(inMoves) - sumMoves(outMoves);

  static Future<List<Map<String, String>>> cashReceivers() async {
    final out = <Map<String, String>>[
      {'uid': managerId, 'name': 'بەڕێوەبەر'},
    ];
    try {
      final q = await receivers.get();
      for (final d in q.docs) {
        if (d.data()['on'] == true) out.add({'uid': d.id, 'name': (d.data()['name'] ?? '').toString()});
      }
    } catch (_) {}
    return out;
  }

  static Future<void> setReceiver(String uid, String name, bool on) async {
    if (on) {
      await receivers.doc(uid).set({'name': name, 'on': true});
    } else {
      try {
        await receivers.doc(uid).delete();
      } catch (_) {}
    }
  }

  // ستاف/ئادمین: داواکاری ڕادەستکردنی هەموو پارەکە
  static Future<void> requestHandover({
    required String fromUid,
    required String fromName,
    required String fromKind, // staff یان admin
    required Map<String, String> to,
    required num amount,
  }) async {
    if (amount <= 0) throw 'هیچ پارەیەک لات نییە';
    await moves.add({
      'fromUid': fromUid,
      'fromName': fromName,
      'fromKind': fromKind,
      'toUid': to['uid'],
      'toName': to['name'],
      'amount': amount,
      'status': 'requested',
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (to['uid'] == managerId) {
      await FirebaseService.notify(audience: 'managers', title: '💵 ڕادەستکردنی پارە', body: '$fromName: ${amount.toStringAsFixed(0)} د');
    } else {
      await FirebaseService.notify(recipientUid: to['uid']!, title: '💵 ڕادەستکردنی پارە', body: '$fromName: ${amount.toStringAsFixed(0)} د');
    }
    await FirebaseService.activity('داواکاری ڕادەستکردنی پارە', '$fromName ← ${to['name']}: ${amount.toStringAsFixed(0)} د');
  }

  // وەرگرتنی داواکارییەک (بەڕێوەبەر، یان ئەو ئادمینەی بۆی نێردراوە)
  static Future<void> receive(Map<String, dynamic> m, String byName) async {
    await moves.doc(m['id'].toString()).update({
      'status': 'received',
      'receivedAt': FieldValue.serverTimestamp(),
      'receivedByName': byName,
    });
    await FirebaseService.notify(recipientUid: (m['fromUid'] ?? '').toString(), title: '✅ پارەکەت وەرگیرا', body: '${((m['amount'] as num?) ?? 0).toStringAsFixed(0)} د — $byName');
    await FirebaseService.audit('وەرگرتنی پارە', '${m['fromName'] ?? ''} ← $byName: ${((m['amount'] as num?) ?? 0).toStringAsFixed(0)} د',
        targetId: (m['fromUid'] ?? '').toString());
  }

  // بەڕێوەبەر: وەرگرتنی ڕاستەوخۆی هەموو پارەی ستافێک/ئادمینێک ← حسابی سفر دەبێتەوە
  static Future<void> receiveAll({required String fromUid, required String fromName, required String fromKind, required num amount}) async {
    if (amount <= 0) throw 'هیچ پارەیەک لای نییە';
    // داواکارییە کراوەکانی ئەو کەسە دادەخرێن چونکە هەمووی وەرگیرا
    final open = await moves.where('fromUid', isEqualTo: fromUid).where('status', isEqualTo: 'requested').get();
    final batch = _db.batch();
    for (final d in open.docs) {
      batch.update(d.reference, {'status': 'replaced'});
    }
    batch.set(moves.doc(), {
      'fromUid': fromUid,
      'fromName': fromName,
      'fromKind': fromKind,
      'toUid': managerId,
      'toName': 'بەڕێوەبەر',
      'amount': amount,
      'status': 'received',
      'createdAt': FieldValue.serverTimestamp(),
      'receivedAt': FieldValue.serverTimestamp(),
      'receivedByName': 'بەڕێوەبەر',
    });
    await batch.commit();
    await FirebaseService.notify(recipientUid: fromUid, title: '✅ پارەکەت وەرگیرا', body: '${amount.toStringAsFixed(0)} د — بەڕێوەبەر');
    await FirebaseService.audit('وەرگرتنی پارە', '$fromName ← بەڕێوەبەر: ${amount.toStringAsFixed(0)} د', targetId: fromUid);
  }

  // ---------------------------------------------------------------- پاداشت و بڕین
  static Future<List<Map<String, dynamic>>> adjustmentsOf(String uid) async =>
      (await adjustments.where('uid', isEqualTo: uid).get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();

  static Future<void> addAdjustment(String uid, String name, String month, num amount, String reason) async {
    if (await isMonthClosed(month)) throw 'ئەم مانگە داخراوە';
    await adjustments.add({
      'uid': uid,
      'name': name,
      'month': month,
      'amount': amount,
      'reason': reason.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await FirebaseService.notify(
        recipientUid: uid, title: amount >= 0 ? '🎁 پاداشت' : '➖ بڕین', body: '${amount.abs().toStringAsFixed(0)} د — $reason');
    await FirebaseService.audit(amount >= 0 ? 'پاداشتی ستاف' : 'بڕینی ستاف', '$name ($month): ${amount.toStringAsFixed(0)} د — $reason', targetId: uid);
  }

  static Future<void> deleteAdjustment(Map<String, dynamic> a) async {
    if (await isMonthClosed((a['month'] ?? '').toString())) throw 'ئەم مانگە داخراوە';
    await adjustments.doc(a['id'].toString()).delete();
    await FirebaseService.audit('سڕینەوەی پاداشت/بڕین', '${a['name'] ?? ''} (${a['month']}): ${a['amount']}', targetId: (a['uid'] ?? '').toString());
  }

  // ---------------------------------------------------------------- داخستنی مانگ و پسوولەی مووچە
  static Future<bool> isMonthClosed(String key) async {
    try {
      return (await monthly.doc(key).get()).data()?['closed'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> payrollOf(String uid) async =>
      (await payroll.where('uid', isEqualTo: uid).get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();

  static Future<List<Map<String, dynamic>>> payrollMonth(String key) async =>
      (await payroll.where('month', isEqualTo: key).get()).docs.map((d) => {...d.data(), 'id': d.id}).toList();

  // بەشی ستاف کە بەڕێوەبەر دەیداتێ ← لە خەرجییەکاندا دەردەکەوێت (kind: staffPay)
  static Future<void> recordStaffPay({required String uid, required String name, required num amount, required String forMonth, String note = ''}) async {
    if (amount <= 0) return;
    final now = DateTime.now();
    await expenses.add({
      'amount': amount,
      'category': 'حەقی ستاف',
      'kind': 'staffPay',
      'staffUid': uid,
      'forMonth': forMonth,
      'note': note.isEmpty ? name : '$name — $note',
      'date': Timestamp.fromDate(now),
      'month': monthKey(now),
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    await FirebaseService.notify(recipientUid: uid, title: '💰 بەشی خۆت پێدرا', body: '${amount.toStringAsFixed(0)} د');
    await FirebaseService.audit('پێدانی بەشی ستاف', '$name ($forMonth): ${amount.toStringAsFixed(0)} د', targetId: uid);
  }

  static Future<num> staffPaidFor(String uid, String forMonth) async {
    final q = await expenses.where('staffUid', isEqualTo: uid).get();
    return q.docs.where((d) => d.data()['forMonth'] == forMonth).fold<num>(0, (s, d) => s + ((d.data()['amount'] as num?) ?? 0));
  }

  // بەشی ستاف لە بڕێک پارەی ڕادەستکراو (٪ لە بەشی بێ فەحس)
  static Future<num> shareOfHandover(String uid, num amount) async {
    final u = (await FirebaseService.users.doc(uid).get()).data() ?? const {};
    final role = (u['staffRole'] ?? '').toString();
    if (role == Catalog.roleAdmin || role == Catalog.roleLab || role == 'role_specialist') return 0;
    final pays = await paymentsOfStaff(uid);
    final net = pays.fold<num>(0, (s, p) => s + paymentNet(p));
    final base = pays.fold<num>(0, (s, p) => s + paymentBase(p));
    final pct = await percentOf(uid, role);
    if (net <= 0) return 0;
    return (amount * (base / net) * pct / 100).round();
  }

  // ڕادەستکردنی سەری مانگ بۆ کاری مانگی پێشووە
  static String handoverMonth() {
    final now = DateTime.now();
    return now.day <= 10 ? prevMonthKey(monthKey(now)) : monthKey(now);
  }

  static Future<void> markPaid(Map<String, dynamic> p) async {
    await payroll.doc(p['id'].toString()).update({'paid': true, 'paidAt': FieldValue.serverTimestamp()});
    // ئەوەی پێشتر لە کاتی ڕادەستکردندا دراوە دووبارە تۆمار ناکرێت
    final already = await staffPaidFor((p['uid'] ?? '').toString(), (p['month'] ?? '').toString());
    final rest = ((p['net'] as num?) ?? 0) - already;
    if (rest > 0) {
      await recordStaffPay(uid: (p['uid'] ?? '').toString(), name: (p['name'] ?? '').toString(), amount: rest, forMonth: (p['month'] ?? '').toString(), note: 'پسوولەی مووچە');
    }
    await FirebaseService.notify(recipientUid: (p['uid'] ?? '').toString(), title: '💰 حەقی مانگ پێدرا', body: '${p['month']}: ${((p['net'] as num?) ?? 0).toStringAsFixed(0)} د');
    await FirebaseService.audit('پێدانی حەقی ستاف', '${p['name'] ?? ''} (${p['month']}): ${((p['net'] as num?) ?? 0).toStringAsFixed(0)} د', targetId: (p['uid'] ?? '').toString());
  }

  // ستافی هەژمار (ئادمین و دکتۆری پسپۆڕ ناژمێردرێن)
  static Future<List<UserAccount>> payStaff() async {
    final q = await FirebaseService.users.where('role', isEqualTo: 'staff').get();
    return q.docs
        .map((d) => UserAccount.fromMap(d.id, d.data()))
        .where((u) => u.status == 'approved' && u.staffRole != Catalog.roleAdmin && u.staffRole != 'role_specialist' && u.staffRole != Catalog.roleLab)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  static Future<List<UserAccount>> admins() async {
    final q = await FirebaseService.users.where('role', isEqualTo: 'staff').where('staffRole', isEqualTo: Catalog.roleAdmin).get();
    return q.docs.map((d) => UserAccount.fromMap(d.id, d.data())).where((u) => u.status == 'approved').toList();
  }

  // ڕاپۆرتی مانگێک (داهات، داشکاندن، حەقی ستاف، خەرجی، قازانج)
  static Future<Map<String, dynamic>> computeMonth(String key, {bool close = false}) async {
    final from = monthStart(key), to = monthStart(nextMonthKey(key));
    final pays = await paymentsBetween(from, to);
    final exps = (await expenses.where('month', isEqualTo: key).get()).docs.map((d) => d.data()).toList();
    final adj = (await adjustments.where('month', isEqualTo: key).get()).docs.map((d) => d.data()).toList();
    final staff = await payStaff();
    final percents = await rolePercents();
    final own = {for (final d in (await staffPay.get()).docs) d.id: (d.data()['percent'] as num?)};
    // حەقی VIP: بەپێی کاتژمێرەکانی هەر پەرستارێک لەم مانگەدا
    final vipShare = <String, num>{}, vipHours = <String, num>{};
    for (final w in (await _db.collection('vipWork').where('month', isEqualTo: key).get()).docs.map((d) => d.data())) {
      final uid = (w['staffUid'] ?? '').toString();
      vipShare[uid] = (vipShare[uid] ?? 0) + ((w['nurseShare'] as num?) ?? 0);
      vipHours[uid] = (vipHours[uid] ?? 0) + ((w['hours'] as num?) ?? 0);
    }

    num income = 0, discounts = 0, staffPayTotal = 0;
    final byStaff = <String, Map<String, dynamic>>{};
    final byService = <String, num>{};
    for (final p in pays) {
      income += paymentNet(p);
      discounts += (p['discount'] as num?) ?? 0;
      final uid = (p['staffUid'] ?? '').toString();
      final s = byStaff.putIfAbsent(uid, () => {'name': (p['staffName'] ?? '').toString(), 'visits': 0, 'income': 0, 'base': 0});
      s['visits'] = (s['visits'] as int) + 1;
      s['income'] = (s['income'] as num) + paymentNet(p);
      s['base'] = (s['base'] as num) + paymentBase(p);
      for (final it in (p['items'] as List?) ?? const []) {
        if (it is Map) {
          final n = (it['name'] ?? '').toString();
          if (n.isNotEmpty) byService[n] = (byService[n] ?? 0) + ((it['amount'] as num?) ?? 0);
        }
      }
    }
    final batch = _db.batch();
    for (final u in staff) {
      final s = byStaff.putIfAbsent(u.uid, () => {'name': u.name, 'visits': 0, 'income': 0, 'base': 0});
      final pct = own[u.uid] ?? percents[u.staffRole] ?? 0;
      final vipEarned = vipShare[u.uid] ?? 0;
      final earned = ((s['base'] as num) * pct / 100).round() + vipEarned;
      num bonus = 0, deduction = 0;
      for (final a in adj.where((a) => a['uid'] == u.uid)) {
        final v = (a['amount'] as num?) ?? 0;
        if (v >= 0) {
          bonus += v;
        } else {
          deduction += -v;
        }
      }
      final net = earned + bonus - deduction;
      s.addAll({'percent': pct, 'earned': earned, 'bonus': bonus, 'deduction': deduction, 'net': net, 'role': u.staffRole, 'vipEarned': vipEarned, 'vipHours': vipHours[u.uid] ?? 0});
      staffPayTotal += net;
      if (close && (s['visits'] as int) + bonus + deduction + vipEarned > 0) {
        batch.set(payroll.doc('${key}_${u.uid}'), {
          'uid': u.uid,
          'name': u.name,
          'month': key,
          'visits': s['visits'],
          'income': s['income'],
          'percent': pct,
          'earned': earned,
          'vipEarned': vipEarned,
          'vipHours': vipHours[u.uid] ?? 0,
          'bonus': bonus,
          'deduction': deduction,
          'net': net,
          'paid': false,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }
    // حەقی ستاف کە لە خەرجییەکاندا تۆمار کراوە جارێکی تر ناژمێردرێت (لە «حەقی ستاف»دایە)
    final expTotal = exps.where((e) => e['kind'] != 'staffPay').fold<num>(0, (a, e) => a + ((e['amount'] as num?) ?? 0));
    final byCategory = <String, num>{};
    for (final e in exps) {
      final c = (e['category'] ?? '').toString();
      byCategory[c] = (byCategory[c] ?? 0) + ((e['amount'] as num?) ?? 0);
    }
    final report = <String, dynamic>{
      'month': key,
      'visits': pays.length,
      'income': income,
      'discounts': discounts,
      'staffPay': staffPayTotal,
      'expenses': expTotal,
      'profit': income - staffPayTotal - expTotal,
      'byStaff': byStaff,
      'byService': byService,
      'byCategory': byCategory,
      'updatedAt': FieldValue.serverTimestamp(),
      if (close) 'closed': true,
      if (close) 'closedAt': FieldValue.serverTimestamp(),
    };
    batch.set(monthly.doc(key), report, SetOptions(merge: true));
    await batch.commit();
    if (close) {
      for (final u in staff) {
        final s = byStaff[u.uid]!;
        if ((s['net'] as num) != 0) {
          await FirebaseService.notify(recipientUid: u.uid, title: '🧾 پسوولەی مووچەی $key', body: '${(s['net'] as num).toStringAsFixed(0)} د');
        }
      }
      await FirebaseService.audit('داخستنی مانگ', '$key — داهات ${income.toStringAsFixed(0)} · قازانج ${(income - staffPayTotal - expTotal).toStringAsFixed(0)}');
    }
    return report;
  }

  static Future<Map<String, dynamic>> computeYear(int year) async {
    num income = 0, staffPayTotal = 0, exp = 0, discounts = 0;
    int visits = 0;
    final months = <String, dynamic>{};
    for (var m = 1; m <= 12; m++) {
      final key = monthKey(DateTime(year, m));
      if (monthStart(key).isAfter(DateTime.now())) break;
      var r = (await monthly.doc(key).get()).data();
      r ??= await computeMonth(key);
      income += (r['income'] as num?) ?? 0;
      staffPayTotal += (r['staffPay'] as num?) ?? 0;
      exp += (r['expenses'] as num?) ?? 0;
      discounts += (r['discounts'] as num?) ?? 0;
      visits += (r['visits'] as num?)?.toInt() ?? 0;
      months[key] = {'income': r['income'] ?? 0, 'profit': r['profit'] ?? 0};
    }
    final report = {
      'year': year,
      'visits': visits,
      'income': income,
      'discounts': discounts,
      'staffPay': staffPayTotal,
      'expenses': exp,
      'profit': income - staffPayTotal - exp,
      'months': months,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    await yearly.doc('$year').set(report);
    return report;
  }

  // خۆکار: کاتێک بەڕێوەبەر ئەپەکە دەکاتەوە، ڕاپۆرتی مانگی پێشوو (و ساڵی پێشوو لە کانووندا) ئامادە دەکرێت
  static bool _autoDone = false;
  static Future<void> autoReports() async {
    if (_autoDone) return;
    _autoDone = true;
    try {
      final prev = prevMonthKey(monthKey(DateTime.now()));
      if (!(await monthly.doc(prev).get()).exists) {
        final r = await computeMonth(prev);
        await FirebaseService.notify(
            audience: 'managers',
            title: '📊 ڕاپۆرتی مانگی $prev ئامادەیە',
            body: 'داهات ${((r['income'] as num?) ?? 0).toStringAsFixed(0)} د · قازانج ${((r['profit'] as num?) ?? 0).toStringAsFixed(0)} د');
      }
      final lastYear = DateTime.now().year - 1;
      if (!(await yearly.doc('$lastYear').get()).exists) {
        final hasData = (await monthly.where('month', isGreaterThanOrEqualTo: '$lastYear-01').where('month', isLessThanOrEqualTo: '$lastYear-12').limit(1).get()).docs.isNotEmpty;
        if (hasData) {
          final r = await computeYear(lastYear);
          await FirebaseService.notify(
              audience: 'managers', title: '📊 ڕاپۆرتی ساڵی $lastYear ئامادەیە', body: 'کۆی داهات ${((r['income'] as num?) ?? 0).toStringAsFixed(0)} د');
        }
      }
    } catch (_) {
      _autoDone = false;
    }
  }

  // ---------------------------------------------------------------- خەرجییەکان
  static const List<String> expenseCategories = ['مووچەی ئادمین', 'کەرەستەی پزیشکی', 'هاتوچۆ و سووتەمەنی', 'کرێ', 'ئینتەرنێت و تەلەفۆن', 'ڕیکلام', 'شتی تر'];

  static Future<void> addExpense({required num amount, required String category, required String note, required DateTime date, Uint8List? photo}) async {
    final key = monthKey(date);
    if (await isMonthClosed(key)) throw 'ئەم مانگە داخراوە';
    await expenses.add({
      'amount': amount,
      'category': category,
      'note': note.trim(),
      'date': Timestamp.fromDate(date),
      'month': key,
      if (photo != null) 'photo': Blob(photo),
      'createdAt': FieldValue.serverTimestamp(),
      'retainUntil': AppStore.retainUntilFromNow(),
    });
    await FirebaseService.audit('خەرجی', '$category: ${amount.toStringAsFixed(0)} د — $note');
  }

  static Future<void> deleteExpense(String id, Map<String, dynamic> e) async {
    if (await isMonthClosed((e['month'] ?? '').toString())) throw 'ئەم مانگە داخراوە';
    await expenses.doc(id).delete();
    await FirebaseService.audit('سڕینەوەی خەرجی', '${e['category'] ?? ''}: ${e['amount']} د');
  }

  // ---------------------------------------------------------------- CSV بۆ Excel
  static String csv(List<List<Object?>> rows) => '\uFEFF${rows.map((r) => r.map((c) {
            final s = (c ?? '').toString().replaceAll('"', '""');
            return s.contains(',') || s.contains('\n') || s.contains('"') ? '"$s"' : s;
          }).join(',')).join('\n')}';
}
