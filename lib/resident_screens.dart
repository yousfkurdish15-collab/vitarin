// resident_screens.dart
// شاشەکانی دکتۆری نیشتەجێی خولاوە:
//   ResidentHelpCard      — پەرستار (فایلی بێ دکتۆری پسپۆڕ): پرسیار، ژمارەی دکتۆری ئەکتیڤ، داواکاری سەردانی دکتۆر
//   ResidentToolsCard     — دکتۆری خولاوە لە شاشەی سەرداندا: ڕەچەتە، فەحس، ناردن بۆ نەخۆشخانە
//   ResidentQuestionsTab  — داشبۆردی دکتۆری خولاوە: پرسیار و ئاگادارییەکانی پەرستاران
//   ResidentRequestCard   — بەڕێوەبەر/ئادمین: ڕەزامەندی لەسەر داواکاری سەردانی دکتۆر
//   LinkResidentButton    — بەڕێوەبەر: دکتۆری خولاوە بۆ فایلێکی چالاک لە جیاتی دکتۆری پسپۆڕ
//   NoResidentBanner      — بەڕێوەبەر: ١ کاتژمێر هیچ دکتۆرێکی خولاوە ئەکتیڤ نییە

import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_store.dart';
import 'care_screens.dart';
import 'case_detail_screen.dart';
import 'contact_service.dart';
import 'firebase_service.dart';
import 'patient_extras.dart';
import 'resident_service.dart';
import 'tr.dart';

const Color _teal = Color(0xFF2C7A7B);
const Color _doc = Color(0xFF2B6CB0);

void _snack(BuildContext context, String t, [Color c = Colors.green]) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

Widget _callButton(String phone) => phone.isEmpty
    ? const SizedBox.shrink()
    : TextButton.icon(
        onPressed: () => launchUrl(Uri.parse('tel:$phone')),
        icon: const Icon(Icons.call, color: Colors.green),
        label: Text(phone, textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.green)),
      );

// ================================================================ پەرستار: یارمەتی دکتۆری خەفەر
class ResidentHelpCard extends StatefulWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final UserAccount? staff;
  const ResidentHelpCard({super.key, required this.caseId, required this.c, this.staff});

  @override
  State<ResidentHelpCard> createState() => _ResidentHelpCardState();
}

class _ResidentHelpCardState extends State<ResidentHelpCard> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _duty = ResidentService.streamDuty();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _mine =
      ResidentService.streamMine(widget.caseId, FirebaseService.currentUid ?? '');

  Future<void> _ask() async {
    final text = TextEditingController();
    final photos = <Uint8List>[];
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('پرسیار لە دکتۆری خەفەر')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: text, maxLines: 4, decoration: InputDecoration(labelText: tr('کێشەکە بنووسە'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                for (final p in photos) ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(p, width: 60, height: 60, fit: BoxFit.cover)),
                if (photos.length < 3)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 50, maxWidth: 800, maxHeight: 800);
                      if (img == null) return;
                      final b = await img.readAsBytes();
                      if (b.length <= 200 * 1024) setD(() => photos.add(b));
                    },
                    icon: const Icon(Icons.photo),
                    label: Text(tr('وێنە')),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _doc),
              onPressed: () => Navigator.pop(dc, text.text.trim().isNotEmpty),
              child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ResidentService.ask(
        caseId: widget.caseId,
        c: widget.c,
        text: text.text.trim(),
        photos: photos,
        byName: widget.staff?.name ?? '',
        byPhone: widget.staff?.phone ?? '',
      );
      if (mounted) _snack(context, tr('پرسیارەکە بۆ دکتۆری خەفەر نێردرا ✓'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  Future<void> _requestVisit() async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('داواکاری سەردانی دکتۆری خولاوە')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('بەڕێوەبەر یان ئادمین ڕەزامەندی دەدات و دکتۆر دەنێرێت.'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 8),
          TextField(controller: note, maxLines: 3, decoration: InputDecoration(labelText: tr('بۆچی دکتۆر پێویستە؟'), border: const OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _doc),
            onPressed: () => Navigator.pop(dc, note.text.trim().isNotEmpty),
            child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ResidentService.requestVisit(widget.caseId, widget.c, note.text, widget.staff?.name ?? '');
      if (mounted) _snack(context, tr('داواکارییەکە نێردرا ✓ چاوەڕێی ڕەزامەندی بە.'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  late final Future<bool> _enabled = ResidentService.anyResident();

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: _enabled,
        builder: (context, s) => s.data == true ? _card(context) : const SizedBox.shrink(),
      );

  Widget _card(BuildContext context) {
    final req = widget.c['residentRequest'] is Map ? Map<String, dynamic>.from(widget.c['residentRequest'] as Map) : null;
    return Card(
      color: const Color(0xFFEBF8FF),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.medical_services, color: _doc),
            const SizedBox(width: 6),
            Expanded(child: Text(tr('🩺 دکتۆری خەفەر (خولاوە)'), style: const TextStyle(fontWeight: FontWeight.bold, color: _doc))),
          ]),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _duty,
            builder: (context, snap) {
              final active = ResidentService.activeFrom(snap.data);
              if (active.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(tr('ئێستا هیچ دکتۆرێکی خولاوە ئەکتیڤ نییە.'), style: const TextStyle(color: Colors.grey)),
                );
              }
              return Column(children: [
                for (final r in active)
                  Row(children: [
                    const Icon(Icons.circle, size: 10, color: Colors.green),
                    const SizedBox(width: 6),
                    Expanded(child: Text(tr('د. {0}', [r['name']]))),
                    _callButton(r['phone'] ?? ''),
                  ]),
              ]);
            },
          ),
          Wrap(spacing: 8, runSpacing: 6, children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _doc),
              onPressed: _ask,
              icon: const Icon(Icons.chat, color: Colors.white, size: 18),
              label: Text(tr('پرسیار لە دکتۆر'), style: const TextStyle(color: Colors.white)),
            ),
            if (req == null || req['status'] != 'requested')
              OutlinedButton.icon(
                onPressed: _requestVisit,
                icon: const Icon(Icons.directions_car, color: _doc, size: 18),
                label: Text(tr('داوای سەردانی دکتۆر'), style: const TextStyle(color: _doc)),
              ),
          ]),
          if (req != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                req['status'] == 'requested'
                    ? tr('⏳ داواکاری دکتۆر چاوەڕێی ڕەزامەندییە')
                    : req['status'] == 'approved'
                        ? tr('✅ داواکاری دکتۆر پەسەند کرا')
                        : tr('✕ داواکاری دکتۆر ڕەتکرایەوە'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _mine,
            builder: (context, snap) {
              final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
                ..sort((a, b) => ((b.data()['at'] as Timestamp?)?.millisecondsSinceEpoch ?? 0).compareTo((a.data()['at'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
              if (docs.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Divider(),
                for (final d in docs.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${d.data()['kind'] == 'alert' ? '🚨' : '❓'} ${d.data()['text'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                        (d.data()['answer'] ?? '').toString().isEmpty
                            ? tr('⏳ چاوەڕێی وەڵامی دکتۆر')
                            : '🩺 ${tr('د. {0}', [d.data()['answerBy'] ?? ''])}: ${d.data()['answer']}',
                        style: TextStyle(color: (d.data()['answer'] ?? '').toString().isEmpty ? Colors.grey : _doc),
                      ),
                    ]),
                  ),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

// ================================================================ دکتۆری خولاوە لە شاشەی سەرداندا
class ResidentToolsCard extends StatelessWidget {
  final String caseId;
  final String visitId;
  final Map<String, dynamic> c;
  final Map<String, dynamic> visit;
  final UserAccount? staff;
  const ResidentToolsCard({super.key, required this.caseId, required this.visitId, required this.c, required this.visit, this.staff});

  @override
  Widget build(BuildContext context) {
    final referred = visit['hospitalReferral'] == true;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrescriptionsSection(caseId: caseId, c: c, isDoctor: true, myName: staff?.name ?? ''),
      CareLabRequestsSection(caseId: caseId, c: c, isDoctor: true, myName: staff?.name ?? ''),
      const SizedBox(height: 6),
      referred
          ? Card(
              color: Colors.red.shade50,
              child: ListTile(leading: const Icon(Icons.local_hospital, color: Colors.red), title: Text(tr('🏥 نێردرا بۆ نەخۆشخانە'))),
            )
          : OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(12), side: const BorderSide(color: Colors.red)),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dc) => AlertDialog(
                    title: Text(tr('ناردن بۆ نەخۆشخانە')),
                    content: Text(tr('ئەم نەخۆشە بنێردرێت بۆ نەخۆشخانە؟ بەڕێوەبەر ئاگادار دەکرێتەوە.')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () => Navigator.pop(dc, true),
                        child: Text(tr('بەڵێ'), style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );
                if (ok != true || !context.mounted) return;
                try {
                  await ResidentService.referToHospital(caseId, visitId, c, staff?.name ?? '');
                  if (context.mounted) _snack(context, tr('بەڕێوەبەر ئاگادار کرایەوە ✓'));
                } catch (e) {
                  if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
                }
              },
              icon: const Icon(Icons.local_hospital, color: Colors.red),
              label: Text(tr('🏥 ناردن بۆ نەخۆشخانە'), style: const TextStyle(color: Colors.red)),
            ),
    ]);
  }
}

// ================================================================ داشبۆردی دکتۆری خولاوە: پرسیار و ئاگادارییەکان
class ResidentQuestionsTab extends StatefulWidget {
  final UserAccount account;
  const ResidentQuestionsTab({super.key, required this.account});

  @override
  State<ResidentQuestionsTab> createState() => _ResidentQuestionsTabState();
}

class _ResidentQuestionsTabState extends State<ResidentQuestionsTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ResidentService.streamAll();
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _me = ContactService.onDuty.doc(widget.account.uid).snapshots();

  Future<void> _answer(String id, Map<String, dynamic> q) async {
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('وەڵامی دکتۆر')),
        content: TextField(controller: t, maxLines: 4, decoration: InputDecoration(labelText: tr('ڕێنمایی بۆ پەرستار'), border: const OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _doc),
            onPressed: () => Navigator.pop(dc, t.text.trim().isNotEmpty),
            child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ResidentService.answer(id, q, t.text, widget.account.name);
      if (mounted) _snack(context, tr('وەڵامەکە نێردرا ✓'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _me,
      builder: (context, meSnap) {
        final d = meSnap.data?.data();
        final active = d != null && ContactService.isDutyActive(d);
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
            final docs = snap.data!.docs;
            final open = docs.where((x) => (x.data()['answer'] ?? '').toString().isEmpty).toList();
            final done = docs.where((x) => (x.data()['answer'] ?? '').toString().isNotEmpty).take(20).toList();
            return ListView(padding: const EdgeInsets.all(12), children: [
              if (!active)
                Card(
                  color: Colors.orange.shade50,
                  child: ListTile(
                    leading: const Icon(Icons.info, color: Colors.orange),
                    title: Text(tr('تۆ ئێستا ئەکتیڤ نیت. پرسیارەکان بۆ دکتۆری ئەکتیڤ دەنێردرێن.')),
                  ),
                ),
              if (open.isEmpty && done.isEmpty)
                Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('هیچ پرسیارێک نییە'), style: const TextStyle(color: Colors.grey)))),
              if (open.isNotEmpty) Text(tr('چاوەڕێی وەڵام ({0})', [open.length]), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
              for (final x in open) _card(x.id, x.data(), true),
              if (done.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(tr('وەڵامدراوەکان'), style: const TextStyle(fontWeight: FontWeight.bold)),
                for (final x in done) _card(x.id, x.data(), false),
              ],
            ]);
          },
        );
      },
    );
  }

  Widget _card(String id, Map<String, dynamic> q, bool open) {
    final chronic = ((q['chronicDiseases'] as List?) ?? const []).join('، ');
    final vit = q['vitals'] is Map ? Map<String, dynamic>.from(q['vitals'] as Map) : null;
    return Card(
      color: q['kind'] == 'alert' ? Colors.red.shade50 : null,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${q['kind'] == 'alert' ? '🚨' : '❓'} ${q['patientName'] ?? ''}${(q['age'] ?? '').toString().isNotEmpty ? ' · ${tr('تەمەن: {0}', [q['age']])}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          if (chronic.isNotEmpty) Text(tr('نەخۆشی درێژخایەن: {0}', [chronic]), style: const TextStyle(fontSize: 12)),
          AllergyBanner(q['allergies']),
          if (vit != null) VitalsText(vit),
          const SizedBox(height: 4),
          Text((q['text'] ?? '').toString()),
          if (q['photos'] is List && (q['photos'] as List).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, children: [
                for (final p in (q['photos'] as List).whereType<Blob>())
                  GestureDetector(
                    onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(p.bytes)))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(p.bytes, width: 70, height: 70, fit: BoxFit.cover)),
                  ),
              ]),
            ),
          Row(children: [
            Expanded(child: Text('👩‍⚕️ ${q['byName'] ?? ''} · ${AppStore.formatTimestamp(q['at'])}', style: const TextStyle(fontSize: 12, color: Colors.grey))),
            _callButton((q['byPhone'] ?? '').toString()),
          ]),
          if (open)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: _doc),
                onPressed: () => _answer(id, q),
                icon: const Icon(Icons.reply, color: Colors.white, size: 18),
                label: Text(tr('وەڵامدانەوە'), style: const TextStyle(color: Colors.white)),
              ),
            )
          else
            Text('🩺 ${tr('د. {0}', [q['answerBy'] ?? ''])}: ${q['answer']}', style: const TextStyle(color: _doc)),
        ]),
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر/ئادمین: داواکاری سەردانی دکتۆر
class ResidentRequestCard extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool canDecide;
  const ResidentRequestCard({super.key, required this.caseId, required this.c, required this.canDecide});

  @override
  Widget build(BuildContext context) {
    final req = c['residentRequest'] is Map ? Map<String, dynamic>.from(c['residentRequest'] as Map) : null;
    if (req == null) return const SizedBox.shrink();
    final status = (req['status'] ?? '').toString();
    return Card(
      color: const Color(0xFFEBF8FF),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('🩺 داواکاری سەردانی دکتۆری خولاوە'), style: const TextStyle(fontWeight: FontWeight.bold, color: _doc)),
          Text('${req['byName'] ?? ''}: ${req['note'] ?? ''}'),
          Text(
            status == 'requested' ? tr('⏳ چاوەڕێی ڕەزامەندی') : status == 'approved' ? tr('✅ پەسەند کرا') : tr('✕ ڕەتکرایەوە'),
            style: const TextStyle(fontSize: 12),
          ),
          if (status == 'approved' && (req['newCaseId'] ?? '').toString().isNotEmpty)
            TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: req['newCaseId'].toString(), viewer: CaseViewer.manager))),
              child: Text(tr('کردنەوەی فایلی سەردانی دکتۆر')),
            ),
          if (status == 'requested' && canDecide)
            Wrap(spacing: 8, children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () async {
                  try {
                    final id = await ResidentService.approveVisit(caseId, c);
                    if (!context.mounted) return;
                    _snack(context, tr('فایلێکی نوێ دروست کرا ✓ ئێستا دکتۆرێکی خولاوە بنێرە.'));
                    Navigator.push(context, MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: id, viewer: CaseViewer.manager)));
                  } catch (e) {
                    if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
                  }
                },
                icon: const Icon(Icons.check, color: Colors.white),
                label: Text(tr('ڕەزامەندی'), style: const TextStyle(color: Colors.white)),
              ),
              OutlinedButton(
                onPressed: () async {
                  try {
                    await ResidentService.rejectVisit(caseId, c);
                  } catch (e) {
                    if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
                  }
                },
                child: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: Colors.red)),
              ),
            ]),
        ]),
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر: دکتۆری خولاوە بۆ فایلی چالاک
class LinkResidentButton extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  const LinkResidentButton({super.key, required this.caseId, required this.c});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () async {
        final list = await ResidentService.approvedResidents();
        if (!context.mounted) return;
        if (list.isEmpty) return _snack(context, tr('هیچ دکتۆرێکی خولاوەی پەسەندکراو نییە.'), Colors.orange);
        final pick = await showDialog<Map<String, String>>(
          context: context,
          builder: (dc) => SimpleDialog(
            title: Text(tr('هەڵبژاردنی دکتۆری خولاوە')),
            children: [for (final r in list) SimpleDialogOption(onPressed: () => Navigator.pop(dc, r), child: Text(tr('د. {0}', [r['name']])))],
          ),
        );
        if (pick == null || !context.mounted) return;
        try {
          await ResidentService.linkToCase(caseId, c, pick);
          if (context.mounted) _snack(context, tr('دکتۆرەکە پەیوەست کرا ✓'));
        } catch (e) {
          if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
        }
      },
      icon: const Icon(Icons.medical_services, color: _doc),
      label: Text(tr('پەیوەستکردنی دکتۆری خولاوە'), style: const TextStyle(color: _doc)),
    );
  }
}

// ================================================================ بەڕێوەبەر: ١ کاتژمێر هیچ دکتۆرێکی خولاوە ئەکتیڤ نییە
class NoResidentBanner extends StatefulWidget {
  const NoResidentBanner({super.key});

  @override
  State<NoResidentBanner> createState() => _NoResidentBannerState();
}

class _NoResidentBannerState extends State<NoResidentBanner> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _duty = ResidentService.streamDuty();
  late final Future<bool> _haveResidents = ResidentService.anyResident();
  final DateTime _since = DateTime.now();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _haveResidents,
      builder: (context, have) {
        if (have.data != true) return const SizedBox.shrink();
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _duty,
          builder: (context, snap) {
            if (!snap.hasData) return const SizedBox.shrink();
            final docs = snap.data!.docs.map((d) => d.data()).toList();
            if (docs.any(ContactService.isDutyActive)) return const SizedBox.shrink();
            final ended = docs.map((d) => d['until']).whereType<Timestamp>().map((t) => t.toDate()).where((t) => t.isBefore(DateTime.now())).toList()..sort();
            final noneSince = ended.isNotEmpty ? ended.last : _since;
            final gap = DateTime.now().difference(noneSince);
            if (gap < const Duration(hours: 1)) return const SizedBox.shrink();
            return Material(
              color: _doc,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  const Icon(Icons.medical_services, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(tr('⚠️ هیچ دکتۆرێکی خولاوە ئەکتیڤ نییە (ماوەی {0} کاتژمێر)', [gap.inHours]),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ]),
              ),
            );
          },
        );
      },
    );
  }
}
