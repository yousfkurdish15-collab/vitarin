// patient_extras.dart
// زیادکراوەکانی بەشی نەخۆش (2026-12-28):
// هەستیاری (دەرمان بە وێنە، خواردن، شتی تر)، ئەندامانی خێزان (داواکاری بۆ کەسێکی تر)،
// شوێنی پاشەکەوتکراو، و یاریدەدەرەکانی پیشاندان بۆ ستاف/دکتۆر.

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'media_widgets.dart';
import 'firebase_service.dart';
import 'tr.dart';

const Color _teal = Color(0xFF2C7A7B);

// ---------------------------------------------------------------- هەستیاری
// users.allergies / cases.allergies:
// {drug: bool, drugText: '', drugPhotos: [Blob], food: bool, foodText: '', other: bool, otherText: ''}
bool hasAllergies(dynamic a) =>
    a is Map && (a['drug'] == true || a['food'] == true || a['other'] == true);

String allergyText(dynamic a) {
  if (!hasAllergies(a)) return '';
  final m = a as Map;
  final parts = <String>[];
  if (m['drug'] == true) {
    final t = (m['drugText'] ?? '').toString().trim();
    final photos = ((m['drugPhotos'] as List?) ?? const []).length;
    parts.add(tr('💊 دەرمان: {0}', [t.isEmpty ? (photos > 0 ? tr('(بە وێنە)') : '-') : t]));
  }
  if (m['food'] == true) parts.add(tr('🍽️ خواردن: {0}', [(m['foodText'] ?? '-').toString()]));
  if (m['other'] == true) parts.add(tr('📝 تر: {0}', [(m['otherText'] ?? '-').toString()]));
  return parts.join('\n');
}

List<Uint8List> allergyPhotos(dynamic a) => a is Map
    ? ((a['drugPhotos'] as List?) ?? const []).whereType<Blob>().map((b) => b.bytes).toList()
    : const [];

// کارتی سوور بۆ ستاف و دکتۆر (لە سەرەوەی فایل)
class AllergyBanner extends StatelessWidget {
  final dynamic allergies;
  const AllergyBanner(this.allergies, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!hasAllergies(allergies)) return const SizedBox.shrink();
    final photos = allergyPhotos(allergies);
    return Card(
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.red, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('⚠️ هەستیاری هەیە'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Text(allergyText(allergies), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
            if (photos.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                for (final p in photos)
                  InkWell(
                    onTap: () => showImageFull(context, p),
                    child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(p, width: 70, height: 70, fit: BoxFit.cover)),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

// بەشی هەستیاری بۆ تۆمارکردن و پڕۆفایل: سێ جۆر، هەر یەکێک کە دیاری کرا خانەکەی دەکرێتەوە
class AllergyEditor extends StatefulWidget {
  final Map<String, dynamic> value; // ڕاستەوخۆ دەگۆڕدرێت
  final bool initiallyOpen;
  const AllergyEditor({super.key, required this.value, this.initiallyOpen = false});

  @override
  State<AllergyEditor> createState() => _AllergyEditorState();
}

class _AllergyEditorState extends State<AllergyEditor> {
  Map<String, dynamic> get v => widget.value;
  late final _drug = TextEditingController(text: (v['drugText'] ?? '').toString());
  late final _food = TextEditingController(text: (v['foodText'] ?? '').toString());
  late final _other = TextEditingController(text: (v['otherText'] ?? '').toString());
  late bool _open = hasAllergies(v) || widget.initiallyOpen;

  @override
  void dispose() {
    _drug.dispose();
    _food.dispose();
    _other.dispose();
    super.dispose();
  }

  List<Blob> get _photos => ((v['drugPhotos'] as List?) ?? const []).whereType<Blob>().toList();

  // وێنەی بچووک (≤120 KB) بۆ ئەوەی فایلی نەخۆش لە سنووری Firestore تێنەپەڕێت
  Future<void> _addPhoto(ImageSource source) async {
    Uint8List? b;
    try {
      final x = await ImagePicker().pickImage(source: source, imageQuality: 50, maxWidth: 640, maxHeight: 640);
      if (x != null) b = await x.readAsBytes();
    } catch (_) {}
    if (b == null || !mounted) return;
    final bytes = b;
    if (bytes.length > 120 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('وێنەکە زۆر گەورەیە')), backgroundColor: Colors.red));
      return;
    }
    setState(() => v['drugPhotos'] = [..._photos, Blob(bytes)].take(3).toList());
  }

  Widget _kind(String key, String label, IconData icon, TextEditingController c, String textKey, String hint) {
    final on = v[key] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          value: on,
          activeColor: Colors.red,
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon, color: on ? Colors.red : Colors.grey),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          onChanged: (x) => setState(() => v[key] = x == true),
        ),
        if (on)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              controller: c,
              maxLines: 2,
              onChanged: (t) => v[textKey] = t.trim(),
              decoration: InputDecoration(labelText: hint, border: const OutlineInputBorder(), isDense: true),
            ),
          ),
        if (on && key == 'drug') ...[
          Text(tr('ئەگەر ناوی دەرمانەکە نازانیت، وێنەی دەرمانەکە یان قوتووەکەی دابنێ:'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var i = 0; i < _photos.length; i++)
                Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(_photos[i].bytes, width: 64, height: 64, fit: BoxFit.cover)),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: InkWell(
                      onTap: () => setState(() => v['drugPhotos'] = [..._photos]..removeAt(i)),
                      child: const CircleAvatar(radius: 10, backgroundColor: Colors.red, child: Icon(Icons.close, size: 12, color: Colors.white)),
                    ),
                  ),
                ]),
              if (_photos.length < 3) ...[
                IconButton(icon: const Icon(Icons.camera_alt, color: _teal), tooltip: tr('کامێرا'), onPressed: () => _addPhoto(ImageSource.camera)),
                IconButton(icon: const Icon(Icons.photo_library, color: _teal), tooltip: tr('گەلەری'), onPressed: () => _addPhoto(ImageSource.gallery)),
              ],
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        initiallyExpanded: _open,
        onExpansionChanged: (x) => setState(() => _open = x),
        leading: const Icon(Icons.warning_amber, color: Colors.red),
        title: Text(tr('هەستیاری (ئەلێرجی)'), style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(hasAllergies(v) ? tr('هەستیاری دیاری کراوە') : tr('ئەگەر هەستیاریت هەیە لێرە دیاری بکە'), style: const TextStyle(fontSize: 12)),
        childrenPadding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          _kind('drug', tr('هەستیاری بە دەرمان'), Icons.medication, _drug, 'drugText', tr('ناوی دەرمانەکە (ئەگەر دەزانیت)')),
          _kind('food', tr('هەستیاری بە خواردن'), Icons.restaurant, _food, 'foodText', tr('کام خواردن؟')),
          _kind('other', tr('هەستیاری بە شتی تر'), Icons.edit_note, _other, 'otherText', tr('بنووسە هەستیاریت بە چی هەیە')),
        ],
      ),
    );
  }
}

// پاککردنەوە پێش پاشەکەوت: ئەو جۆرانەی دیاری نەکراون لادەبرێن
Map<String, dynamic> cleanAllergies(Map<String, dynamic> a) => {
      'drug': a['drug'] == true,
      if (a['drug'] == true) 'drugText': (a['drugText'] ?? '').toString().trim(),
      if (a['drug'] == true) 'drugPhotos': ((a['drugPhotos'] as List?) ?? const []).whereType<Blob>().take(3).toList(),
      'food': a['food'] == true,
      if (a['food'] == true) 'foodText': (a['foodText'] ?? '').toString().trim(),
      'other': a['other'] == true,
      if (a['other'] == true) 'otherText': (a['otherText'] ?? '').toString().trim(),
    };

// ---------------------------------------------------------------- خێزان و شوێن
// پەیوەندییەکان: کلیل ← ناو (کوردی؛ لە داواکاری هەڵدەگیرێت)
const Map<String, String> relationsKu = {
  'self': 'خۆم',
  'mother': 'دایکم',
  'father': 'باوکم',
  'brother': 'براکەم',
  'sister': 'خوشکەکەم',
  'child': 'منداڵەکەم',
};

String relationLabel(String key) => tr(relationsKu[key] ?? key);

// بۆ ستاف و بەڕێوەبەر: نەخۆش چییەتی بۆ خاوەن ئەکاونت
const Map<String, String> _relationsOtherKu = {
  'self': 'خۆی',
  'mother': 'دایکی',
  'father': 'باوکی',
  'brother': 'براکەی',
  'sister': 'خوشکەکەی',
  'child': 'منداڵەکەی',
};
String relationLabelOther(String key) => tr(_relationsOtherKu[key] ?? key);

// بەستەری Google Maps لە دەقی "GPS: lat, lng"
String? mapsLinkFrom(String location) {
  final m = RegExp(r'(-?\d{1,3}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)').firstMatch(location);
  if (m == null) return null;
  return 'https://www.google.com/maps/search/?api=1&query=${m.group(1)},${m.group(2)}';
}

// دوگمەی کردنەوەی شوێن لە Google Maps (بۆ ستاف)
class OpenMapButton extends StatelessWidget {
  final String location;
  const OpenMapButton(this.location, {super.key});

  @override
  Widget build(BuildContext context) {
    final link = mapsLinkFrom(location);
    if (link == null) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.map, color: Colors.blue),
        label: Text(tr('کردنەوە لە Google Maps'), style: const TextStyle(color: Colors.blue)),
      ),
    );
  }
}

// ---------------------------------------------------------------- دەرمانەکانی ئەمڕۆ (لە ڕەچەتە پەسەندکراوەکانی دکتۆر)
class TodayMedicinesCard extends StatefulWidget {
  final String patientUid;
  const TodayMedicinesCard({super.key, required this.patientUid});

  @override
  State<TodayMedicinesCard> createState() => _TodayMedicinesCardState();
}

class _TodayMedicinesCardState extends State<TodayMedicinesCard> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamMyPrescriptions(widget.patientUid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final rows = <(String, String)>[]; // (دەرمان، وردەکاری)
        for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
          final at = d.data()['createdAt'];
          if (at is! Timestamp || d.data()['hiddenByPatient'] == true) continue;
          final s = at.toDate();
          final start = DateTime(s.year, s.month, s.day);
          final dayNo = today.difference(start).inDays + 1;
          for (final m in (d.data()['items'] as List?) ?? const []) {
            if (m is! Map) continue;
            final days = int.tryParse((m['days'] ?? '').toString()) ?? 0;
            if (days > 0 && dayNo > days) continue; // تەواو بووە
            if (days == 0 && dayNo > 1) continue; // ماوەی دیاری نەکراو: تەنها ڕۆژی یەکەم
            final parts = <String>[
              if ((m['dose'] ?? '').toString().isNotEmpty) m['dose'].toString(),
              if ((m['perDay'] ?? '').toString().isNotEmpty) tr('{0} جار لە ڕۆژێکدا', [m['perDay']]),
              if (days > 0) tr('ڕۆژی {0} لە {1}', [dayNo, days]),
            ];
            rows.add(((m['name'] ?? '').toString(), parts.join(' · ')));
          }
        }
        if (rows.isEmpty) return const SizedBox.shrink();
        return Card(
          color: const Color(0xFFF0FFF4),
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: _teal)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('💊 دەرمانەکانی ئەمڕۆ'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal, fontSize: 16)),
                const SizedBox(height: 6),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '• ${r.$1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (r.$2.isNotEmpty) TextSpan(text: ' — ${r.$2}'),
                    ])),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
