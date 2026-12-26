// catalog.dart
// لیستە گۆڕاوەکان کە بەڕێوەبەر خۆی خاڵیان بۆ زیاد و کەم دەکات:
//   treatments  چارەسەرەکان (نەخۆش دەیبینێت)
//   diseases    نەخۆشییە درێژخایەنەکان (تۆمارکردن و ڕێکخستن)
//   followUps   جۆرەکانی بەدواداچوون (ستاف لە کاتی داخستنی سەرداندا هەڵیدەبژێرێت)
//   staffRoles  ڕۆڵەکانی ستاف (فۆرمی تۆمارکردنی ستاف)
//
// هەموویان لە Firestore ـی collection ـی catalogItems دان.
// تا بەڕێوەبەر یەکەم گۆڕانکاری نەکات، خاڵە بنەڕەتییەکانی خوارەوە پیشان دەدرێن،
// و لە یەکەم گۆڕانکاریدا خۆکارانە پاشەکەوت دەکرێن (بە هەمان ID، بۆ ئەوەی داتای کۆن تێکنەچێت).
// خاڵی سڕاوە بە تەواوی ناسڕێتەوە، تەنها دەشاردرێتەوە (active = false)،
// بۆ ئەوەی فایلی کۆنی نەخۆشەکان هێشتا ناوەکەیان پیشان بدەن.

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'main.dart';
import 'tr.dart';

class CatalogItem {
  final String id;
  final String list;
  final String nameKu;
  final String nameAr;
  final String nameEn;
  final String descKu;
  final String descAr;
  final String descEn;
  final bool active;
  final bool needsDays; // بۆ followUps: ژمارەی ڕۆژ پێویستە
  final bool needsDoctor; // بۆ followUps: ناوی دکتۆر پێویستە
  final int order;

  const CatalogItem({
    required this.id,
    required this.list,
    required this.nameKu,
    this.nameAr = '',
    this.nameEn = '',
    this.descKu = '',
    this.descAr = '',
    this.descEn = '',
    this.active = true,
    this.needsDays = false,
    this.needsDoctor = false,
    this.order = 0,
  });

  factory CatalogItem.fromMap(String id, Map<String, dynamic> m) => CatalogItem(
        id: id,
        list: (m['list'] ?? '').toString(),
        nameKu: (m['nameKu'] ?? '').toString(),
        nameAr: (m['nameAr'] ?? '').toString(),
        nameEn: (m['nameEn'] ?? '').toString(),
        descKu: (m['descKu'] ?? '').toString(),
        descAr: (m['descAr'] ?? '').toString(),
        descEn: (m['descEn'] ?? '').toString(),
        active: m['active'] != false,
        needsDays: m['needsDays'] == true,
        needsDoctor: m['needsDoctor'] == true,
        order: (m['order'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'list': list,
        'nameKu': nameKu,
        'nameAr': nameAr,
        'nameEn': nameEn,
        'descKu': descKu,
        'descAr': descAr,
        'descEn': descEn,
        'active': active,
        'needsDays': needsDays,
        'needsDoctor': needsDoctor,
        'order': order,
      };

  // ناو بە زمانی ئێستا؛ ئەگەر وەرگێڕان نەبوو، کوردییەکە
  String name([String? lang]) {
    final l = lang ?? AppLocalization.currentLang;
    if (l == 'ar' && nameAr.isNotEmpty) return nameAr;
    if (l == 'en' && nameEn.isNotEmpty) return nameEn;
    return nameKu;
  }

  String desc([String? lang]) {
    final l = lang ?? AppLocalization.currentLang;
    if (l == 'ar' && descAr.isNotEmpty) return descAr;
    if (l == 'en' && descEn.isNotEmpty) return descEn;
    return descKu;
  }
}

class Catalog {
  static const String treatments = 'treatments';
  static const String diseases = 'diseases';
  static const String followUps = 'followUps';
  static const String staffRoles = 'staffRoles';
  static const String procedures = 'procedures';

  static Map<String, String> get listTitles => {
    treatments: tr('خزمەتگوزارییەکان'),
    diseases: tr('نەخۆشییە درێژخایەنەکان'),
    followUps: tr('جۆرەکانی بەدواداچوون'),
    staffRoles: tr('ڕۆڵەکانی ستاف'),
    procedures: tr('کردارەکانی پەرستار'),
  };

  // ID ـە جێگیرەکانی ڕۆڵ کە یاساکانی Firestore پشتیان پێدەبەستن (ئەمانە لاببرێن، دەسەڵاتەکان تێکدەچن)
  static const String roleNurse = 'role_nurse';
  static const String roleLab = 'role_lab';
  static const String roleAdmin = 'role_admin';

  static CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('catalogItems');

  // هەر گۆڕانکارییەک لە Firestore ئەم ژمارەیە زیاد دەکات و شاشەکان نوێ دەبنەوە
  static final ValueNotifier<int> version = ValueNotifier<int>(0);
  static final Map<String, List<CatalogItem>> _stored = {};
  static StreamSubscription? _sub;

  // لە main() دا یەکجار بانگ دەکرێت. خوێندنەوەی ئەم لیستانە بۆ هەمووانە (بۆ فۆرمی تۆمارکردن)
  static void start() {
    _sub?.cancel();
    _sub = _col.snapshots().listen((snap) {
      _stored.clear();
      for (final d in snap.docs) {
        final item = CatalogItem.fromMap(d.id, d.data());
        _stored.putIfAbsent(item.list, () => []).add(item);
      }
      for (final l in _stored.values) {
        l.sort((a, b) => a.order.compareTo(b.order));
      }
      version.value++;
    }, onError: (_) {
      // ئەگەر خوێندنەوە شکستی هێنا، خاڵە بنەڕەتییەکان بەکاردێن
    });
  }

  static bool isSeeded(String list) => (_stored[list] ?? []).isNotEmpty;

  // هەموو خاڵەکان (لەگەڵ شاردراوەکان) - بۆ پیشاندانی ناوی کۆن
  static List<CatalogItem> all(String list) => isSeeded(list) ? _stored[list]! : (defaults[list] ?? []);

  // تەنها خاڵە چالاکەکان - بۆ هەڵبژاردن
  static List<CatalogItem> active(String list) => all(list).where((i) => i.active).toList();

  static CatalogItem? find(String list, String id) {
    for (final i in all(list)) {
      if (i.id == id) return i;
    }
    return null;
  }

  // ناوی خاڵێک بە ID. ئەگەر نەدۆزرایەوە (بۆ نموونە نەخۆشییەکی دەستنووس)، دەقەکە وەک خۆی
  static String nameOf(String list, String id, [String? lang]) {
    final item = find(list, id);
    if (item != null) return item.name(lang);
    return AppLocalization.get(id);
  }

  // ---------------------------------------------------------- گۆڕانکاری (تەنها بەڕێوەبەر)
  // یەکەم جار خاڵە بنەڕەتییەکان پاشەکەوت دەکات
  static Future<void> _ensureSeeded(String list) async {
    final existing = await _col.where('list', isEqualTo: list).limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final item in defaults[list] ?? const <CatalogItem>[]) {
      batch.set(_col.doc(item.id), item.toMap());
    }
    await batch.commit();
  }

  static Future<String> add(CatalogItem item) async {
    await _ensureSeeded(item.list);
    final maxOrder = all(item.list).fold<int>(0, (m, i) => i.order > m ? i.order : m);
    final data = item.toMap()..['order'] = maxOrder + 1;
    final ref = await _col.add(data);
    return ref.id;
  }

  static Future<void> update(CatalogItem item) async {
    await _ensureSeeded(item.list);
    await _col.doc(item.id).set(item.toMap());
  }

  // سڕینەوەی تەواو (بەڕێوەبەر)
  static Future<void> delete(CatalogItem item) async {
    await _ensureSeeded(item.list);
    await _col.doc(item.id).delete();
    try {
      await FirebaseFirestore.instance.collection('servicePrices').doc(item.id).delete();
    } catch (_) {}
  }

  // شاردنەوە (نەک سڕینەوە)، بۆ ئەوەی داتای کۆن ناوەکەی بمێنێت
  static Future<void> setActive(CatalogItem item, bool active) async {
    await _ensureSeeded(item.list);
    await _col.doc(item.id).update({'active': active});
  }

  static Future<void> move(CatalogItem item, int direction) async {
    await _ensureSeeded(item.list);
    final items = all(item.list);
    final index = items.indexWhere((i) => i.id == item.id);
    final target = index + direction;
    if (index < 0 || target < 0 || target >= items.length) return;
    final other = items[target];
    final batch = FirebaseFirestore.instance.batch();
    // ئەگەر order ـەکان وەک یەک بوون، ژمارەی نوێ دادەنرێت
    batch.update(_col.doc(item.id), {'order': target});
    batch.update(_col.doc(other.id), {'order': index});
    for (var i = 0; i < items.length; i++) {
      if (i != index && i != target) batch.update(_col.doc(items[i].id), {'order': i});
    }
    await batch.commit();
  }

  // ---------------------------------------------------------- خاڵە بنەڕەتییەکان
  static const Map<String, List<CatalogItem>> defaults = {
    treatments: [
      CatalogItem(
        id: 'treat_cannula',
        list: treatments,
        order: 1,
        nameKu: 'دانانی کانۆلا',
        nameAr: 'تركيب كانيولا',
        nameEn: 'Cannula Insertion',
        descKu: 'دانانی دەماری دەست بۆ پێدانی چارەسەری شلە و دەرمان.',
        descAr: 'تركيب وريد في اليد لإعطاء المحاليل والأدوية.',
        descEn: 'Inserting an IV cannula for fluids and medication.',
      ),
      CatalogItem(
        id: 'treat_im_injection',
        list: treatments,
        order: 2,
        nameKu: 'لێدانی دەرزی عەزەڵە',
        nameAr: 'حقن عضل',
        nameEn: 'Intramuscular Injection',
        descKu: 'دەرزی چارەسەری بەپێی ڕێنمایی پزیشک.',
        descAr: 'حقنة علاجية حسب وصفة الطبيب.',
        descEn: 'Therapeutic injection as prescribed by a doctor.',
      ),
      // خزمەتگوزارییەکانی بەڵگەنامەی پڕۆژە
      CatalogItem(id: 'treat_treatment', list: treatments, order: 3, nameKu: 'چارەسەر', nameAr: 'علاج', nameEn: 'Treatment',
          descKu: 'چارەسەری ماڵەوە بەپێی ڕێنمایی پزیشک.', descAr: 'علاج منزلي حسب توجيه الطبيب.', descEn: 'Home treatment as directed by a doctor.'),
      CatalogItem(id: 'treat_therapy', list: treatments, order: 4, nameKu: 'تێراپی', nameAr: 'علاج طبيعي', nameEn: 'Therapy'),
      CatalogItem(id: 'treat_bp', list: treatments, order: 5, nameKu: 'پشکنینی فشاری خوێن', nameAr: 'قياس ضغط الدم', nameEn: 'Blood Pressure Check'),
      CatalogItem(id: 'treat_sugar', list: treatments, order: 6, nameKu: 'پشکنینی شەکر', nameAr: 'فحص السكر', nameEn: 'Blood Sugar Check'),
      CatalogItem(id: 'treat_pulse', list: treatments, order: 7, nameKu: 'پشکنینی لێدانی دڵ (Pulse)', nameAr: 'قياس النبض', nameEn: 'Pulse'),
      CatalogItem(id: 'treat_spo2', list: treatments, order: 8, nameKu: 'ڕێژەی ئۆکسجین (SpO₂)', nameAr: 'نسبة الأكسجين', nameEn: 'Oxygen Saturation'),
      CatalogItem(id: 'treat_resp', list: treatments, order: 9, nameKu: 'ڕێژەی هەناسەدان', nameAr: 'معدل التنفس', nameEn: 'Respiration'),
      CatalogItem(id: 'treat_temp', list: treatments, order: 10, nameKu: 'پلەی گەرمی لەش', nameAr: 'درجة الحرارة', nameEn: 'Temperature'),
    ],
    procedures: [
      CatalogItem(id: 'proc_cannula', list: procedures, order: 1, nameKu: 'دانانی کانۆلا', nameAr: 'تركيب كانيولا', nameEn: 'Cannula insertion'),
      CatalogItem(id: 'proc_injection', list: procedures, order: 2, nameKu: 'دەرزی', nameAr: 'حقنة', nameEn: 'Injection'),
      CatalogItem(id: 'proc_medication', list: procedures, order: 3, nameKu: 'پێدانی دەرمان', nameAr: 'إعطاء الدواء', nameEn: 'Medication administration'),
      CatalogItem(id: 'proc_therapy', list: procedures, order: 4, nameKu: 'تێراپی', nameAr: 'علاج طبيعي', nameEn: 'Therapy'),
      CatalogItem(id: 'proc_catheter', list: procedures, order: 5, nameKu: 'سۆندەی میز (Urinary catheter)', nameAr: 'قسطرة بولية', nameEn: 'Urinary catheter'),
      CatalogItem(id: 'proc_ng_tube', list: procedures, order: 6, nameKu: 'NG tube', nameAr: 'أنبوب أنفي معدي', nameEn: 'NG tube'),
      CatalogItem(id: 'proc_drain', list: procedures, order: 7, nameKu: 'لابردنی درێنی نەشتەرگەری', nameAr: 'إزالة الدرنقة الجراحية', nameEn: 'Surgical drain removal'),
      CatalogItem(id: 'proc_blood_draw', list: procedures, order: 8, nameKu: 'وەرگرتنی خوێن بۆ تاقیگە', nameAr: 'سحب الدم للمختبر', nameEn: 'Blood draw for lab'),
    ],
    // ID ـەکان هەمان کلیلە کۆنەکانن، بۆ ئەوەی نەخۆشە تۆمارکراوەکان تێکنەچن
    diseases: [
      CatalogItem(id: 'disease_bp', list: diseases, order: 1, nameKu: 'بەرزبوونی پەستانی خوێن (زەخت)', nameAr: 'ارتفاع ضغط الدم', nameEn: 'High Blood Pressure'),
      CatalogItem(id: 'disease_diabetes', list: diseases, order: 2, nameKu: 'شەکرە', nameAr: 'السكري', nameEn: 'Diabetes'),
      CatalogItem(id: 'disease_heart', list: diseases, order: 3, nameKu: 'نەخۆشی دڵ', nameAr: 'أمراض القلب', nameEn: 'Heart Disease'),
      CatalogItem(id: 'disease_heart_attack', list: diseases, order: 4, nameKu: 'جەڵتەی دڵ', nameAr: 'نوبة قلبية', nameEn: 'Heart Attack'),
      CatalogItem(id: 'disease_stroke', list: diseases, order: 5, nameKu: 'جەڵتەی مێشک', nameAr: 'سكتة دماغية', nameEn: 'Stroke'),
      CatalogItem(id: 'disease_kidney', list: diseases, order: 6, nameKu: 'نەخۆشی گورچیلە', nameAr: 'أمراض الكلى', nameEn: 'Kidney Disease'),
      CatalogItem(id: 'disease_cancer', list: diseases, order: 7, nameKu: 'شێرپەنجە', nameAr: 'السرطان', nameEn: 'Cancer'),
      CatalogItem(id: 'disease_thyroid', list: diseases, order: 8, nameKu: 'نەخۆشی غوودە', nameAr: 'أمراض الغدة', nameEn: 'Thyroid Disease'),
      CatalogItem(id: 'disease_other', list: diseases, order: 9, nameKu: 'نەخۆشی تر', nameAr: 'مرض آخر', nameEn: 'Other Disease'),
    ],
    followUps: [
      CatalogItem(id: 'fu_daily_treatment', list: followUps, order: 1, needsDays: true, nameKu: 'چارەسەری ڕۆژانە', nameAr: 'علاج يومي', nameEn: 'Daily treatment'),
      CatalogItem(id: 'fu_iv_cannula', list: followUps, order: 2, needsDays: true, nameKu: 'دەرمان پێدان لە ڕێگەی کانۆلاوە', nameAr: 'إعطاء الدواء عن طريق الكانيولا', nameEn: 'IV medication via cannula'),
      CatalogItem(id: 'fu_specialist', list: followUps, order: 3, needsDoctor: true, nameKu: 'داخلبوون لەسەر دکتۆری پسپۆر', nameAr: 'الدخول تحت إشراف طبيب اختصاص', nameEn: 'Admitted under a specialist doctor'),
      CatalogItem(id: 'fu_hospital', list: followUps, order: 4, nameKu: 'ناردن بۆ نەخۆشخانە', nameAr: 'إحالة إلى المستشفى', nameEn: 'Referred to hospital'),
    ],
    staffRoles: [
      CatalogItem(id: 'role_nurse', list: staffRoles, order: 1, nameKu: 'پەرستار', nameAr: 'ممرض', nameEn: 'Nurse'),
      CatalogItem(id: 'role_specialist', list: staffRoles, order: 2, nameKu: 'دکتۆری پسپۆڕ', nameAr: 'طبيب اختصاص', nameEn: 'Specialist Doctor'),
      CatalogItem(id: 'role_resident', list: staffRoles, order: 3, nameKu: 'دکتۆری نیشتەجێی خولاوە', nameAr: 'طبيب مقيم دوري', nameEn: 'Rotating Resident Doctor'),
      CatalogItem(id: 'role_lab', list: staffRoles, order: 4, nameKu: 'تاقیگە', nameAr: 'مختبر', nameEn: 'Laboratory'),
      CatalogItem(id: 'role_admin', list: staffRoles, order: 5, nameKu: 'ئادمین', nameAr: 'مسؤول', nameEn: 'Admin'),
    ],
  };
}
