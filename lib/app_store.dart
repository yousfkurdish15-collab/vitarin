// app_store.dart
// مۆدێلی بەکارهێنەر و فەنکشنە یاریدەدەرەکان (ژمارە، پاسۆرد، تەمەن، کات).
// داتاکان ئێستا لە Firebase دان؛ بڕوانە firebase_service.dart.

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'tr.dart';

class UserAccount {
  String uid;
  String name;
  String phone; // هەمیشە بە شێوەی 07XXXXXXXXX
  String email; // ئارەزوومەندانە
  Uint8List? photo; // وێنەی پڕۆفایل (ئارەزوومەندانە، بچووک کراوە)
  String role; // 'patient' یان 'staff'
  String status; // بۆ ستاف: 'pending' یان 'approved'
  String staffRole; // بۆ ستاف: پەرستار، دکتۆر ...
  String age;
  String birthDate; // ڕۆژی لەدایکبوون YYYY-MM-DD (تەمەن لێیەوە هەژمار دەکرێت)
  String gender;
  String bloodGroup;
  String address;
  List<String> chronicDiseases;
  bool blocked; // بلۆک کراوە لەلایەن بەڕێوەبەرەوە (داتاکەی دەمێنێتەوە)
  bool archived; // بەڕێوەبەر خستوویەتییە ئەرشیف (تەنها لە لیستی چالاک لادەبرێت؛ دەتوانێت بچێتە ژوورەوە)
  bool deleted; // نەخۆش خۆی ئەکاونتەکەی سڕیوەتەوە (داتاکەی ٣ ساڵ دەمێنێتەوە)
  Map<String, dynamic> allergies; // هەستیاری: دەرمان (بە وێنە)، خواردن، شتی تر
  List<Map<String, dynamic>> family; // کۆن: ئێستا لە users/{uid}/family هەڵدەگیرێن
  String homeLocation; // دوایین شوێنی پاشەکەوتکراو (ناونیشان + GPS)

  UserAccount({
    this.uid = '',
    required this.name,
    required this.phone,
    this.email = '',
    this.photo,
    this.role = 'patient',
    this.status = '',
    this.staffRole = '',
    this.age = '',
    this.birthDate = '',
    this.gender = '',
    this.bloodGroup = '',
    this.address = '',
    List<String>? chronicDiseases,
    this.blocked = false,
    this.archived = false,
    this.deleted = false,
    Map<String, dynamic>? allergies,
    List<Map<String, dynamic>>? family,
    this.homeLocation = '',
  })  : chronicDiseases = chronicDiseases ?? [],
        allergies = allergies ?? {},
        family = family ?? [];

  factory UserAccount.fromMap(String uid, Map<String, dynamic> m) {
    return UserAccount(
      uid: uid,
      name: (m['name'] ?? '').toString(),
      phone: (m['phone'] ?? '').toString(),
      email: (m['email'] ?? '').toString(),
      photo: m['photo'] is Blob ? (m['photo'] as Blob).bytes : null,
      role: (m['role'] ?? 'patient').toString(),
      status: (m['status'] ?? '').toString(),
      staffRole: (m['staffRole'] ?? '').toString(),
      // ئەگەر ڕۆژی لەدایکبوون هەبێت، تەمەن هەمیشە نوێ هەژمار دەکرێت
      age: AppStore.parseAge((m['birthDate'] ?? '').toString())?.toString() ?? (m['age'] ?? '').toString(),
      birthDate: (m['birthDate'] ?? '').toString(),
      gender: (m['gender'] ?? '').toString(),
      bloodGroup: (m['bloodGroup'] ?? '').toString(),
      address: (m['address'] ?? '').toString(),
      chronicDiseases: (m['chronicDiseases'] as List?)?.map((e) => e.toString()).toList() ?? [],
      blocked: m['blocked'] == true,
      archived: m['archived'] == true,
      deleted: m['deleted'] == true,
      allergies: m['allergies'] is Map ? Map<String, dynamic>.from(m['allergies'] as Map) : {},
      family: ((m['family'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(),
      homeLocation: (m['homeLocation'] ?? '').toString(),
    );
  }

  // ئەو خانانەی نەخۆش خۆی دەتوانێت بیانگۆڕێت (ژمارە، ڕۆڵ و دۆخ نا)
  Map<String, dynamic> editableFields() => {
        'name': name,
        'email': email,
        'age': age,
        if (birthDate.isNotEmpty) 'birthDate': birthDate,
        'gender': gender,
        'bloodGroup': bloodGroup,
        'address': address,
        'chronicDiseases': chronicDiseases,
        'allergies': allergies,
      };

  Map<String, dynamic> toMap() => {
        ...editableFields(),
        'phone': phone,
        'role': role,
        if (status.isNotEmpty) 'status': status,
        if (staffRole.isNotEmpty) 'staffRole': staffRole,
      };
}

class AppStore {
  // گۆڕینی ژمارەی کوردی/عەرەبی بۆ ئینگلیزی و لابردنی هەموو شتێک جگە لە ژمارە و +
  static String normalizePhone(String input) {
    final buffer = StringBuffer();
    for (final ch in normalizeDigits(input).split('')) {
      if (RegExp(r'[0-9+]').hasMatch(ch)) buffer.write(ch);
    }
    return buffer.toString();
  }

  // شێوەی یەکگرتوو: 07701234567 (+9647701234567 و 009647701234567 و 9647701234567 هەموو دەبنە ئەمە)
  static String canonicalPhone(String input) {
    String p = normalizePhone(input).replaceAll('+', '');
    if (p.startsWith('00')) p = p.substring(2);
    if (p.startsWith('964')) p = '0${p.substring(3)}';
    return p;
  }

  static bool isValidPhone(String input) => RegExp(r'^07\d{9}$').hasMatch(canonicalPhone(input));

  // بۆ ئیمەیڵی Firebase: 07701234567 ← 9647701234567
  static String toInternationalPhone(String input) {
    final p = canonicalPhone(input);
    return p.startsWith('0') ? '964${p.substring(1)}' : p;
  }

  // گۆڕینی ژمارەی کوردی/عەرەبی بۆ ئینگلیزی و هێشتنەوەی خاڵ (بۆ نرخ)
  static String normalizeDigits(String input) {
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final buffer = StringBuffer();
    for (final ch in input.trim().split('')) {
      final e = eastern.indexOf(ch);
      final p = persian.indexOf(ch);
      if (e >= 0) {
        buffer.write(e);
      } else if (p >= 0) {
        buffer.write(p);
      } else if (ch == '٫') {
        buffer.write('.');
      } else if (ch != ',' && ch != '،') {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  // یەک یاسا بۆ پاسۆرد لە هەموو شوێنێک: لانیکەم ٦ پیت، پیت + ژمارە
  static bool isValidPassword(String p) {
    final hasLetter = RegExp(r'\p{L}', unicode: true).hasMatch(p);
    final hasDigit = RegExp(r'[0-9٠-٩۰-۹]').hasMatch(p);
    return p.length >= 6 && hasLetter && hasDigit;
  }

  // تەمەن: تەنها ژمارە لە نێوان ١ و ١٢٠
  // ڕۆژی لەدایکبوون (YYYY-MM-DD) → تەمەن
  static DateTime? parseBirthDate(String input) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(normalizeDigits(input.trim()));
    if (m == null) return null;
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  static int ageFromBirth(DateTime b, [DateTime? now]) {
    final n = now ?? DateTime.now();
    var a = n.year - b.year;
    if (n.month < b.month || (n.month == b.month && n.day < b.day)) a--;
    return a;
  }

  static String formatBirthDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // هەڵبژاردنی ڕۆژی لەدایکبوون: سەرەتا ساڵ، پاشان مانگ و ڕۆژ
  static Future<String?> pickBirthDate(BuildContext context, String current) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: parseBirthDate(current) ?? DateTime(now.year - 30, 1, 1),
      firstDate: DateTime(now.year - 120),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
      helpText: tr('ڕۆژی لەدایکبوونت هەڵبژێرە'),
    );
    return d == null ? null : formatBirthDate(d);
  }

  static int? parseAge(String input) {
    final b = parseBirthDate(input);
    if (b != null) {
      final a = ageFromBirth(b);
      return (a < 0 || a > 120) ? null : a;
    }
    final n = int.tryParse(normalizePhone(input).replaceAll('+', ''));
    if (n == null || n < 1 || n > 120) return null;
    return n;
  }

  static String normalizeName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

  // ماوەی هەڵگرتنی فایلەکان: ٣ ساڵ
  static const int retentionDays = 3 * 365 + 1;
  static Timestamp retainUntilFromNow() =>
      Timestamp.fromDate(DateTime.now().add(const Duration(days: retentionDays)));

  static Timestamp timestampOf(DateTime d) => Timestamp.fromDate(d);

  static String formatDay(dynamic t) {
    if (t is! Timestamp) return '-';
    final n = t.toDate();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)}';
  }

  static String formatDate(DateTime n) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)} | ${two(n.hour)}:${two(n.minute)}';
  }

  // کاتی Firestore بۆ دەق (کاتێک هێشتا لە سێرڤەر نەگەیشتووە null ـە، بۆیە کاتی ئێستا پیشان دەدرێت)
  static String formatTimestamp(dynamic t) {
    if (t is Timestamp) return formatDate(t.toDate());
    return formatDate(DateTime.now());
  }
}
