// lab_screens.dart
//   LabSampleCard      — پەرستار لە شاشەی سەردان: جۆری تیوب، ئامادەکاری، کۆدی نموونە، وەرگرتن / گەیاندن / دووبارە
//   NurseSamplesBanner — پەرستار: نموونەی نەگەیەنراو بە تاقیگە
//   LabHome            — ئەکاونتی تاقیگە: نموونەکان · ئاستی ئاسایی · حسابی تاقیگە
//   ManagerLabCard     — بەڕێوەبەر لە فایلی فەحس: دۆخی نموونە، ئەنجام، «پەسەند و ناردن بۆ نەخۆش»، ناردنەوە، بڕین
//   LabResultsView     — پیشاندانی ئەنجام بە ئاستی ئاسایی و سوور بۆ نائاسایی (نەخۆش، دکتۆر، بەڕێوەبەر)
//   LabTrendTable      — خشتەی بەراوردی فەحسە دووبارەکان (بەرزبوونەوە / نزمبوونەوە)
//   LabAccountScreen   — حیسابی تاقیگە (لای تاقیگە و لای بەڕێوەبەر)
//   LabDelayBanner     — بەڕێوەبەر: نموونەیەک ٣ کاتژمێر لای پەرستار ماوەتەوە

import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'accounts_service.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'lab_service.dart';
import 'manager_delete.dart';
import 'tr.dart';

const Color _teal = Color(0xFF2C7A7B);
const Color _green = Color(0xFF2F855A);
const Color _purple = Color(0xFF6B46C1);

void _snack(BuildContext context, String t, [Color c = Colors.green]) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

String _m(num v) => tr('{0} د', [v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')]);

String sampleStatusLabel(String s) => switch (s) {
      LabService.taken => tr('🩸 نموونە وەرگیرا (لای پەرستارە)'),
      LabService.delivered => tr('🚗 گەیەنرا بە تاقیگە'),
      LabService.received => tr('🏥 تاقیگە وەریگرت'),
      LabService.results => tr('🔬 ئەنجام ئامادەیە (چاوەڕێی پەسەندی بەڕێوەبەر)'),
      LabService.rejected => tr('⚠️ نموونە خراپ بوو'),
      LabService.recollect => tr('🔁 پەرستار نێردرایەوە بۆ دووبارە وەرگرتن'),
      LabService.done => tr('✅ نێردرا بۆ نەخۆش'),
      _ => s,
    };

Color flagColor(String f) => f.isEmpty ? Colors.black87 : (f.length == 2 ? Colors.red.shade900 : Colors.red);
String flagText(String f) => switch (f) { 'H' => '↑', 'L' => '↓', 'HH' => '⇈', 'LL' => '⇊', _ => '' };

// ================================================================ پەرستار: نموونە لە شاشەی سەردان
class LabSampleCard extends StatefulWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final String staffName;
  final bool recollectVisit;
  final Future<void> Function()? onRecollected; // سەردانی دووبارە: داخستن بێ واسڵ
  const LabSampleCard({super.key, required this.caseId, required this.c, required this.staffName, this.recollectVisit = false, this.onRecollected});

  @override
  State<LabSampleCard> createState() => _LabSampleCardState();
}

class _LabSampleCardState extends State<LabSampleCard> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _s = LabService.streamSample(widget.caseId);
  late final Future<Map<String, LabRef>> _refs = LabService.refs().catchError((_) => <String, LabRef>{});
  bool _busy = false;

  Future<void> _do(Future<void> Function() f, String ok) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) _snack(context, ok);
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final ids = ((widget.c['labTestIds'] as List?) ?? const []).map((e) => e.toString()).toList();
    final names = ((widget.c['labTests'] as List?) ?? const []).map((e) => e.toString()).toList();
    return Card(
      color: _purple.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _s,
          builder: (context, snap) {
            final s = snap.data?.data();
            final status = (s?['status'] ?? '').toString();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.biotech, color: _purple),
                const SizedBox(width: 6),
                Expanded(child: Text(tr('🧪 نموونەی تاقیگە'), style: const TextStyle(fontWeight: FontWeight.bold, color: _purple))),
              ]),
              const SizedBox(height: 6),
              FutureBuilder<Map<String, LabRef>>(
                future: _refs,
                builder: (context, r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var i = 0; i < names.length; i++)
                    Builder(builder: (_) {
                      final LabRef? ref = i < ids.length ? (r.data ?? const {})[ids[i]] : null;
                      final sample = ref == null ? '' : ref.sample;
                      final tube = ref == null ? '' : ref.tube;
                      final extra = [
                        if (sample.isNotEmpty) sample,
                        if (tube.isNotEmpty) tr('تیوب: {0}', [tube]),
                      ].join(' · ');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• ${names[i]}${extra.isNotEmpty ? '  ($extra)' : ''}', style: const TextStyle(fontSize: 14)),
                      );
                    }),
                ]),
              ),
              if (s != null) ...[
                const Divider(),
                Text(tr('کۆدی نموونە — لەسەر تیوبەکە بینووسە:'), style: const TextStyle(fontSize: 12)),
                SelectableText((s['code'] ?? '').toString(),
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 2, color: _purple)),
                Text(sampleStatusLabel(status), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 8),
              if (widget.recollectVisit && status == LabService.recollect)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _purple, padding: const EdgeInsets.all(12)),
                  onPressed: _busy
                      ? null
                      : () => _do(() async {
                            await LabService.markRecollected(widget.caseId, s!, widget.staffName);
                            await widget.onRecollected?.call();
                          }, tr('نموونەکە دووبارە وەرگیرا و نێردرا ✓')),
                  icon: const Icon(Icons.replay, color: Colors.white),
                  label: Text(tr('نموونەکە دووبارە وەرگیرا و نێردرا'), style: const TextStyle(color: Colors.white)),
                )
              else if (s == null)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _purple, padding: const EdgeInsets.all(12)),
                  onPressed: _busy ? null : () => _do(() => LabService.markTaken(caseId: widget.caseId, c: widget.c, staffName: widget.staffName), tr('نموونە تۆمار کرا ✓')),
                  icon: const Icon(Icons.bloodtype, color: Colors.white),
                  label: Text(tr('نموونە وەرگیرا'), style: const TextStyle(color: Colors.white)),
                )
              else if (status == LabService.taken)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.all(12)),
                  onPressed: _busy ? null : () => _do(() => LabService.markDelivered(widget.caseId, s, widget.staffName), tr('گەیاندن تۆمار کرا ✓')),
                  icon: const Icon(Icons.local_shipping, color: Colors.white),
                  label: Text(tr('گەیاندم بە تاقیگە'), style: const TextStyle(color: Colors.white)),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

// ================================================================ پەرستار: نموونەی نەگەیەنراو
class NurseSamplesBanner extends StatefulWidget {
  final UserAccount account;
  const NurseSamplesBanner({super.key, required this.account});
  @override
  State<NurseSamplesBanner> createState() => _NurseSamplesBannerState();
}

class _NurseSamplesBannerState extends State<NurseSamplesBanner> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _s = LabService.streamMyUndelivered(widget.account.uid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _s,
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) return const SizedBox.shrink();
        return Material(
          color: _purple.withValues(alpha: 0.1),
          child: Column(children: [
            for (final d in docs)
              ListTile(
                dense: true,
                leading: const Icon(Icons.bloodtype, color: _purple),
                title: Text(tr('نموونەی {0} هێشتا نەگەیەنراوە بە تاقیگە', [d.data()['code'] ?? ''])),
                subtitle: Text(AppStore.formatTimestamp(d.data()['takenAt'])),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green),
                  onPressed: () async {
                    try {
                      await LabService.markDelivered(d.id, d.data(), widget.account.name);
                    } catch (e) {
                      if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
                    }
                  },
                  child: Text(tr('گەیاندم'), style: const TextStyle(color: Colors.white)),
                ),
              ),
          ]),
        );
      },
    );
  }
}

// ================================================================ بەڕێوەبەر: نموونەیەک زۆر لای پەرستار ماوەتەوە
class LabDelayBanner extends StatefulWidget {
  const LabDelayBanner({super.key});
  @override
  State<LabDelayBanner> createState() => _LabDelayBannerState();
}

class _LabDelayBannerState extends State<LabDelayBanner> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _s = LabService.samples.where('status', isEqualTo: LabService.taken).snapshots();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _s,
      builder: (context, snap) {
        final late = (snap.data?.docs ?? const []).where((d) {
          final t = d.data()['takenAt'];
          return t is Timestamp && DateTime.now().difference(t.toDate()) > const Duration(hours: 3);
        }).toList();
        if (late.isEmpty) return const SizedBox.shrink();
        return Material(
          color: _purple,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              const Icon(Icons.bloodtype, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('⚠️ {0} نموونە زیاتر لە ٣ کاتژمێرە لای پەرستارە و نەگەیەنراوە: {1}',
                      [late.length, late.map((d) => '${d.data()['code']} (${d.data()['takenByName'] ?? ''})').join('، ')]),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ================================================================ پیشاندانی ئەنجام
class LabResultsView extends StatelessWidget {
  final Map<String, dynamic> r; // cases/{id}/lab/results یان labSamples
  final bool hasSpecialist;
  final bool forPatient;
  const LabResultsView({super.key, required this.r, this.hasSpecialist = false, this.forPatient = false});

  @override
  Widget build(BuildContext context) {
    final rows = ((r['rows'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final old = rows.isEmpty && r['results'] is Map ? Map<String, dynamic>.from(r['results'] as Map) : const <String, dynamic>{};
    final abnormal = rows.any((x) => (x['flag'] ?? '').toString().isNotEmpty);
    final photo = r['photo'] is Blob ? (r['photo'] as Blob).bytes : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (rows.isNotEmpty)
        Table(
          columnWidths: const {0: FlexColumnWidth(3), 1: FlexColumnWidth(2), 2: FlexColumnWidth(2.4)},
          border: TableBorder(horizontalInside: BorderSide(color: Colors.grey.shade300)),
          children: [
            TableRow(
              decoration: BoxDecoration(color: _teal.withValues(alpha: 0.08)),
              children: [
                for (final h in [tr('فەحس'), tr('ئەنجام'), tr('ئاستی ئاسایی')])
                  Padding(padding: const EdgeInsets.all(6), child: Text(h, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
              ],
            ),
            for (final x in rows)
              TableRow(children: [
                Padding(padding: const EdgeInsets.all(6), child: Text('${x['name'] ?? ''}')),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    '${x['value'] ?? ''} ${x['unit'] ?? ''} ${flagText((x['flag'] ?? '').toString())}'.trim(),
                    style: TextStyle(color: flagColor((x['flag'] ?? '').toString()), fontWeight: (x['flag'] ?? '').toString().isNotEmpty ? FontWeight.bold : null),
                  ),
                ),
                Padding(padding: const EdgeInsets.all(6), child: Text('${x['range'] ?? ''}', style: const TextStyle(color: Colors.grey, fontSize: 13))),
              ]),
          ],
        ),
      for (final e in old.entries)
        Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('${e.key}: ${e.value}')),
      if (abnormal)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr('⚠️ ئەنجامی سوور لە دەرەوەی ئاستی ئاساییە.'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        ),
      if (abnormal && forPatient && !hasSpecialist)
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
          child: Text(tr('🩺 تکایە بە زووترین کات سەردانی دکتۆری پسپۆڕ بکە.'), style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.bold)),
        ),
      if ((r['patientNote'] ?? '').toString().isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text('📝 ${r['patientNote']}', style: const TextStyle(fontWeight: FontWeight.w600))),
      if (!forPatient && (r['note'] ?? '').toString().isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr('تێبینی تاقیگە: {0}', [r['note']]), style: const TextStyle(color: Colors.grey))),
      if (photo != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: GestureDetector(
            onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(photo)))),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(photo, width: 70, height: 90, fit: BoxFit.cover)),
              const SizedBox(width: 8),
              Text(tr('وێنەی کاغەزی ئەنجام'), style: const TextStyle(color: _teal)),
            ]),
          ),
        ),
    ]);
  }
}

// ================================================================ خشتەی بەراورد (فەحسە دووبارەکان)
class LabTrendTable extends StatefulWidget {
  final List<String> caseIds; // فایلە بڵاوکراوەکانی نەخۆش
  const LabTrendTable({super.key, required this.caseIds});
  @override
  State<LabTrendTable> createState() => _LabTrendTableState();
}

class _LabTrendTableState extends State<LabTrendTable> {
  late final Future<Map<String, List<(DateTime, String, String)>>> _f = _load();

  Future<Map<String, List<(DateTime, String, String)>>> _load() async {
    final out = <String, List<(DateTime, String, String)>>{};
    for (final id in widget.caseIds.take(40)) {
      try {
        final r = (await FirebaseService.labResultsOf(id).get()).data();
        if (r == null) continue;
        final t = (r['enteredAt'] ?? r['releasedAt']);
        if (t is! Timestamp) continue;
        for (final x in ((r['rows'] as List?) ?? const []).whereType<Map>()) {
          final name = (x['name'] ?? '').toString();
          if (name.isEmpty) continue;
          out.putIfAbsent(name, () => []).add((t.toDate(), (x['value'] ?? '').toString(), (x['flag'] ?? '').toString()));
        }
      } catch (_) {}
    }
    out.removeWhere((_, v) => v.length < 2);
    for (final v in out.values) {
      v.sort((a, b) => a.$1.compareTo(b.$1));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, List<(DateTime, String, String)>>>(
      future: _f,
      builder: (context, snap) {
        final m = snap.data ?? const {};
        if (m.isEmpty) return const SizedBox.shrink();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('📈 خشتەی بەراوردی فەحسەکانم'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal, fontSize: 15)),
              const SizedBox(height: 6),
              for (final e in m.entries) ...[
                Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (var i = 0; i < e.value.length; i++)
                      Container(
                        margin: const EdgeInsets.only(left: 6, top: 4, bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
                        child: Column(children: [
                          Text('${e.value[i].$1.year}/${e.value[i].$1.month}/${e.value[i].$1.day}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          Text(
                            '${e.value[i].$2} ${i == 0 ? '' : _arrow(e.value[i - 1].$2, e.value[i].$2)}',
                            style: TextStyle(fontWeight: FontWeight.bold, color: flagColor(e.value[i].$3)),
                          ),
                        ]),
                      ),
                  ]),
                ),
              ],
            ]),
          ),
        );
      },
    );
  }

  String _arrow(String a, String b) {
    final x = num.tryParse(AppStore.normalizeDigits(a)), y = num.tryParse(AppStore.normalizeDigits(b));
    if (x == null || y == null || x == y) return '';
    return y > x ? '▲' : '▼';
  }
}

// ================================================================ بەڕێوەبەر: نموونە لە فایلی فەحس
class ManagerLabCard extends StatefulWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool canAct;
  final bool realManager;
  final Future<UserAccount?> Function() pickNurse;
  const ManagerLabCard({super.key, required this.caseId, required this.c, required this.canAct, required this.realManager, required this.pickNurse});

  @override
  State<ManagerLabCard> createState() => _ManagerLabCardState();
}

class _ManagerLabCardState extends State<ManagerLabCard> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _s = LabService.streamSample(widget.caseId);
  final _note = TextEditingController();
  bool _busy = false;

  Future<void> _do(Future<void> Function() f, String ok) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) _snack(context, ok);
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _s,
      builder: (context, snap) {
        final s = snap.data?.data();
        if (s == null) return const SizedBox.shrink();
        final status = (s['status'] ?? '').toString();
        return Card(
          color: s['critical'] == true && status == LabService.results ? Colors.red.shade50 : _purple.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(tr('🧪 نموونە {0}', [s['code'] ?? '']), style: const TextStyle(fontWeight: FontWeight.bold, color: _purple))),
                ManagerDeleteButton(ref: LabService.samples.doc(widget.caseId), what: 'نموونەی تاقیگە', label: (s['code'] ?? '').toString()),
              ]),
              Text(sampleStatusLabel(status)),
              Text(
                [
                  tr('وەرگیرا: {0} ({1})', [AppStore.formatTimestamp(s['takenAt']), s['takenByName'] ?? '']),
                  if (s['deliveredAt'] != null) tr('گەیەنرا: {0}', [AppStore.formatTimestamp(s['deliveredAt'])]),
                  if (s['receivedAt'] != null) tr('تاقیگە وەریگرت: {0}', [AppStore.formatTimestamp(s['receivedAt'])]),
                  if (s['resultsAt'] != null) tr('ئەنجام: {0}', [AppStore.formatTimestamp(s['resultsAt'])]),
                  if (((s['recollectCount'] as num?) ?? 0) > 0) tr('دووبارە وەرگیراوە: {0} جار', [s['recollectCount']]),
                ].join('\n'),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              if (s['critical'] == true) Text(tr('🚨 ئەنجامی مەترسیدار تێدایە'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              if (status == LabService.results || status == LabService.done) ...[
                const Divider(),
                LabResultsView(r: s),
              ],
              if (status == LabService.results && widget.canAct) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _note,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: tr('تێبینی بۆ نەخۆش (ئارەزوومەندانە)'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.all(12)),
                  onPressed: _busy ? null : () => _do(() => LabService.approveAndRelease(widget.caseId, widget.c, s, _note.text), tr('ئەنجامەکان بۆ نەخۆش نێردران ✓')),
                  icon: const Icon(Icons.verified, color: Colors.white),
                  label: Text(tr('پەسەند و ناردن بۆ نەخۆش'), style: const TextStyle(color: Colors.white)),
                ),
              ],
              if (status == LabService.rejected) ...[
                const Divider(),
                Text(tr('هۆکار: {0}', [s['rejectReason'] ?? '']), style: const TextStyle(color: Colors.red)),
                if (s['nurseFault'] == true)
                  Text(tr('تاقیگە دەڵێت: خەتای گەیاندنی پەرستار بووە ({0})', [s['takenByName'] ?? '']), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                if (widget.canAct)
                  Wrap(spacing: 8, children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: _purple),
                      onPressed: _busy
                          ? null
                          : () async {
                              final n = await widget.pickNurse();
                              if (n == null) return;
                              await _do(() => LabService.sendRecollect(widget.caseId, widget.c, s, n), tr('پەرستار نێردرا ✓ (بێ پارە و بێ واسڵ)'));
                            },
                      icon: const Icon(Icons.replay, color: Colors.white),
                      label: Text(tr('ناردنەوەی پەرستار (بێ پارە)'), style: const TextStyle(color: Colors.white)),
                    ),
                    if (widget.realManager)
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () async {
                                final a = TextEditingController();
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dc) => AlertDialog(
                                    title: Text(tr('بڕینی پارە لە {0}', [s['takenByName'] ?? ''])),
                                    content: TextField(
                                        controller: a,
                                        keyboardType: TextInputType.number,
                                        decoration: InputDecoration(labelText: tr('بڕ (دینار)'), border: const OutlineInputBorder())),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
                                      ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوت'))),
                                    ],
                                  ),
                                );
                                final v = num.tryParse(AppStore.normalizeDigits(a.text.trim()));
                                if (ok != true || v == null || v <= 0) return;
                                await _do(() => LabService.fineNurse(s, v, 'تێکچوونی نموونەی ${s['code'] ?? ''}'), tr('بڕین تۆمار کرا ✓'));
                              },
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                        label: Text(tr('بڕینی پارە لە پەرستار'), style: const TextStyle(color: Colors.red)),
                      ),
                  ]),
              ],
            ]),
          ),
        );
      },
    );
  }
}

// ================================================================ ئەکاونتی تاقیگە
class LabHome extends StatelessWidget {
  final UserAccount account;
  const LabHome({super.key, required this.account});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        Material(
          color: _purple.withValues(alpha: 0.08),
          child: TabBar(
            labelColor: _purple,
            indicatorColor: _purple,
            tabs: [
              Tab(text: tr('نموونەکان')),
              Tab(text: tr('ئاستی ئاسایی')),
              Tab(text: tr('حسابی تاقیگە')),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(children: [
            _LabSamplesTab(account: account),
            const _LabRefsTab(),
            const LabAccountScreen(manager: false, embedded: true),
          ]),
        ),
      ]),
    );
  }
}

class _LabSamplesTab extends StatefulWidget {
  final UserAccount account;
  const _LabSamplesTab({required this.account});
  @override
  State<_LabSamplesTab> createState() => _LabSamplesTabState();
}

class _LabSamplesTabState extends State<_LabSamplesTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _s = LabService.streamOpen();

  String _gender(String g) => g.isEmpty ? '' : (g == 'female' || g == 'مێ' || g == 'ئافرەت' ? tr('ئافرەت') : tr('پیاو'));

  Future<void> _reject(String id, Map<String, dynamic> s) async {
    final reason = TextEditingController();
    bool fault = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('نموونە خراپە / دووبارە')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: reason, decoration: InputDecoration(labelText: tr('هۆکار (بۆ نموونە: خوێن تێکچووە)'), border: const OutlineInputBorder())),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: fault,
              onChanged: (v) => setD(() => fault = v ?? false),
              title: Text(tr('خەتای گەیاندنی پەرستار بووە')),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dc, reason.text.trim().isNotEmpty),
              child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await LabService.reject(id, s, reason.text, fault, widget.account.name);
      if (mounted) _snack(context, tr('بەڕێوەبەر ئاگادار کرایەوە ✓'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _s,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _purple));
        final docs = [...snap.data!.docs]
          ..sort((a, b) => ((a.data()['takenAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0).compareTo((b.data()['takenAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
        if (docs.isEmpty) return Center(child: Text(tr('هیچ نموونەیەک نییە'), style: const TextStyle(color: Colors.grey)));
        return ListView(padding: const EdgeInsets.all(12), children: [
          for (final d in docs)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Text((d.data()['code'] ?? '').toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _purple, letterSpacing: 1)),
                    const Spacer(),
                    Text([
                      if ((d.data()['age'] ?? '').toString().isNotEmpty) tr('تەمەن: {0}', [d.data()['age']]),
                      _gender((d.data()['gender'] ?? '').toString()),
                    ].where((x) => x.isNotEmpty).join(' · ')),
                  ]),
                  Text(sampleStatusLabel((d.data()['status'] ?? '').toString()), style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(((d.data()['tests'] as List?) ?? const []).whereType<Map>().map((t) => t['name']).join('، ')),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (d.data()['status'] == LabService.delivered || d.data()['status'] == LabService.taken)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: _purple),
                        onPressed: () async {
                          try {
                            await LabService.labReceived(d.id, d.data(), widget.account.name);
                          } catch (e) {
                            if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
                          }
                        },
                        icon: const Icon(Icons.inventory, color: Colors.white),
                        label: Text(tr('نموونە گەیشت'), style: const TextStyle(color: Colors.white)),
                      ),
                    if (d.data()['status'] == LabService.received)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: _green),
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LabResultsEntryScreen(id: d.id, s: d.data(), labName: widget.account.name))),
                        icon: const Icon(Icons.edit_note, color: Colors.white),
                        label: Text(tr('نووسینی ئەنجام'), style: const TextStyle(color: Colors.white)),
                      ),
                    if (d.data()['status'] == LabService.received || d.data()['status'] == LabService.delivered)
                      OutlinedButton.icon(
                        onPressed: () => _reject(d.id, d.data()),
                        icon: const Icon(Icons.report, color: Colors.red),
                        label: Text(tr('نموونە خراپە / دووبارە'), style: const TextStyle(color: Colors.red)),
                      ),
                  ]),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------- نووسینی ئەنجام
class LabResultsEntryScreen extends StatefulWidget {
  final String id;
  final Map<String, dynamic> s;
  final String labName;
  const LabResultsEntryScreen({super.key, required this.id, required this.s, required this.labName});
  @override
  State<LabResultsEntryScreen> createState() => _LabResultsEntryScreenState();
}

class _LabResultsEntryScreenState extends State<LabResultsEntryScreen> {
  late final List<Map<String, dynamic>> _tests =
      ((widget.s['tests'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  late final List<TextEditingController> _v = [for (final _ in _tests) TextEditingController()];
  final _note = TextEditingController();
  Uint8List? _photo;
  Map<String, LabRef> _refs = {};
  bool _busy = false;

  String get _g => (widget.s['gender'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    LabService.refs().then((r) {
      if (mounted) setState(() => _refs = r);
    }).catchError((_) {});
  }

  LabRef? _ref(int i) => _refs[(_tests[i]['id'] ?? '').toString()];

  Future<void> _submit() async {
    if (_v.any((c) => c.text.trim().isEmpty)) {
      _snack(context, tr('تکایە ئەنجامی هەموو پشکنینەکان بنووسە'), Colors.orange);
      return;
    }
    final rows = [
      for (var i = 0; i < _tests.length; i++)
        {
          'id': _tests[i]['id'] ?? '',
          'name': _tests[i]['name'] ?? '',
          'value': _v[i].text.trim(),
          'unit': _ref(i)?.unit ?? '',
          'range': LabService.rangeText(_ref(i), _g),
          'flag': LabService.flag(_ref(i), _v[i].text, _g),
        },
    ];
    setState(() => _busy = true);
    try {
      await LabService.submitResults(caseId: widget.id, s: widget.s, rows: rows, note: _note.text, photo: _photo, labName: widget.labName);
      if (!mounted) return;
      _snack(context, tr('ئەنجامەکان نێردران بۆ بەڕێوەبەر ✓'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('ئەنجامی {0}', [widget.s['code'] ?? ''])), backgroundColor: _purple, foregroundColor: Colors.white),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        for (var i = 0; i < _tests.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: StatefulBuilder(builder: (context, setRow) {
              final f = LabService.flag(_ref(i), _v[i].text, _g);
              return TextField(
                controller: _v[i],
                onChanged: (_) => setRow(() {}),
                style: TextStyle(color: flagColor(f), fontWeight: f.isNotEmpty ? FontWeight.bold : null),
                decoration: InputDecoration(
                  labelText: '${_tests[i]['name']}',
                  suffixText: '${_ref(i)?.unit ?? ''} ${flagText(f)}',
                  helperText: LabService.rangeText(_ref(i), _g).isEmpty ? null : tr('ئاسایی: {0}', [LabService.rangeText(_ref(i), _g)]),
                  border: const OutlineInputBorder(),
                ),
              );
            }),
          ),
        TextField(controller: _note, maxLines: 3, decoration: InputDecoration(labelText: tr('تێبینی تاقیگە'), border: const OutlineInputBorder())),
        const SizedBox(height: 8),
        Row(children: [
          if (_photo != null) ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(_photo!, width: 60, height: 80, fit: BoxFit.cover)),
          TextButton.icon(
            onPressed: () async {
              final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 55, maxWidth: 1400, maxHeight: 1800);
              if (img == null) return;
              final b = await img.readAsBytes();
              if (b.length > 400 * 1024) {
                if (context.mounted) _snack(context, tr('وێنەکە زۆر گەورەیە'), Colors.orange);
                return;
              }
              setState(() => _photo = b);
            },
            icon: const Icon(Icons.photo_camera),
            label: Text(tr('وێنەی کاغەزی ئەنجام (ئارەزوومەندانە)')),
          ),
        ]),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.all(14)),
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.send, color: Colors.white),
          label: Text(tr('ناردن بۆ بەڕێوەبەر'), style: const TextStyle(color: Colors.white, fontSize: 16)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- ئاستی ئاسایی (تاقیگە دەینووسێت)
class _LabRefsTab extends StatefulWidget {
  const _LabRefsTab();
  @override
  State<_LabRefsTab> createState() => _LabRefsTabState();
}

class _LabRefsTabState extends State<_LabRefsTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _s = FirebaseService.streamLabTests();

  Future<void> _edit(String id, Map<String, dynamic> d) async {
    final keys = <(String, String, bool)>[
      ('unit', tr('یەکە (بۆ نموونە mg/dL)'), false),
      ('low', tr('کەمترین ئاسایی'), true),
      ('high', tr('زۆرترین ئاسایی'), true),
      ('lowF', tr('کەمترین ئاسایی بۆ ئافرەت (ئەگەر جیاوازە)'), true),
      ('highF', tr('زۆرترین ئاسایی بۆ ئافرەت (ئەگەر جیاوازە)'), true),
      ('critLow', tr('مەترسیدار: کەمتر لە'), true),
      ('critHigh', tr('مەترسیدار: زیاتر لە'), true),
      ('sample', tr('جۆری نموونە (خوێن، میز...)'), false),
      ('tube', tr('ڕەنگی تیوب'), false),
      ('prep', tr('ئامادەکاری نەخۆش (بۆ نموونە ٨ کاتژمێر برسێتی)'), false),
      ('hours', tr('کاتی ئامادەبوونی ئەنجام (کاتژمێر)'), true),
    ];
    final c = {for (final k in keys) k.$1: TextEditingController(text: (d[k.$1] ?? '').toString())};
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text((d['name'] ?? '').toString()),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final k in keys)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: c[k.$1],
                  keyboardType: k.$3 ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                  decoration: InputDecoration(labelText: k.$2, border: const OutlineInputBorder(), isDense: true),
                ),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوت'))),
        ],
      ),
    );
    if (ok != true) return;
    final data = <String, dynamic>{};
    for (final k in keys) {
      final t = AppStore.normalizeDigits(c[k.$1]!.text.trim());
      data[k.$1] = k.$3 ? (t.isEmpty ? null : num.tryParse(t.replaceAll(',', '.'))) : t;
    }
    try {
      await LabService.saveRef(id, data, (d['name'] ?? '').toString());
      if (mounted) _snack(context, tr('پاشەکەوت کرا ✓'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _s,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _purple));
        final docs = snap.data!.docs.where((d) => d.data()['archived'] != true).toList();
        return ListView(padding: const EdgeInsets.all(12), children: [
          Text(tr('بۆ هەر فەحسێک ئاستی ئاسایی و مەترسیدار بنووسە. کاتێک ئەنجام دەنووسیت، نائاسایی خۆکار سوور دەبێت.'), style: const TextStyle(color: Colors.grey)),
          for (final d in docs)
            Card(
              child: ListTile(
                title: Text((d.data()['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text([
                  if (LabService.rangeText(LabRef(d.id, '', d.data()), '').isNotEmpty) '${LabService.rangeText(LabRef(d.id, '', d.data()), '')} ${d.data()['unit'] ?? ''}',
                  if ((d.data()['tube'] ?? '').toString().isNotEmpty) tr('تیوب: {0}', [d.data()['tube']]),
                  if ((d.data()['prep'] ?? '').toString().isNotEmpty) '⚠️ ${d.data()['prep']}',
                ].join(' · ').ifEmpty(tr('هێشتا نەنووسراوە'))),
                trailing: const Icon(Icons.edit, color: _purple),
                onTap: () => _edit(d.id, d.data()),
              ),
            ),
        ]);
      },
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

// ================================================================ حیسابی تاقیگە
class LabAccountScreen extends StatefulWidget {
  final bool manager;
  final bool embedded;
  const LabAccountScreen({super.key, required this.manager, this.embedded = false});
  @override
  State<LabAccountScreen> createState() => _LabAccountScreenState();
}

class _LabAccountScreenState extends State<LabAccountScreen> {
  late Future<(List<Map<String, dynamic>>, num?, List<Map<String, dynamic>>)> _f = _load();

  Future<(List<Map<String, dynamic>>, num?, List<Map<String, dynamic>>)> _load() async =>
      (await LabService.unpaid(), await LabService.labPercent(), await LabService.payoutHistory());

  Widget _split(num amount, num? pct, {double size = 15}) {
    if (pct == null) {
      return Text(tr('ڕێژەی تاقیگە هێشتا دیاری نەکراوە'), style: const TextStyle(color: Colors.grey, fontSize: 12));
    }
    final lab = (amount * pct / 100).round();
    Widget side(String t, num v, Color c) => Expanded(
          child: Column(children: [
            Text(t, style: TextStyle(fontWeight: FontWeight.bold, color: c, fontSize: size)),
            Text(_m(v), style: TextStyle(color: c, fontSize: size - 1)),
          ]),
        );
    return Row(children: [
      side(tr('٪{0} بۆ تاقیگە', [pct]), lab, _purple),
      side(tr('٪{0} بۆ ئەپەکە', [100 - pct]), amount - lab, _green),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final body = FutureBuilder<(List<Map<String, dynamic>>, num?, List<Map<String, dynamic>>)>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _purple));
        final (list, pct, history) = snap.data!;
        final total = list.fold<num>(0, (s, x) => s + ((x['amount'] as num?) ?? 0));
        return RefreshIndicator(
          onRefresh: () async => setState(() => _f = _load()),
          child: ListView(padding: const EdgeInsets.all(12), children: [
            Card(
              color: _purple.withValues(alpha: 0.06),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  Text(tr('کۆی پارەی فەحسە ئەنجامدراوەکان (هێشتا نەدراوە)')),
                  Text(_m(total), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _purple)),
                  Text(tr('{0} نموونە', [list.length]), style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  _split(total, pct, size: 17),
                  if (widget.manager && list.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: _purple, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                      onPressed: pct == null
                          ? null
                          : () async {
                              final share = (total * pct / 100).round();
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (dc) => AlertDialog(
                                  title: Text(tr('ناردنی پارەی تاقیگە')),
                                  content: Text(tr('{0} بۆ تاقیگە دەنێریت؟ حیسابی تاقیگە سفر دەبێتەوە.', [_m(share)])),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
                                    ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('بەڵێ'))),
                                  ],
                                ),
                              );
                              if (ok != true) return;
                              try {
                                await LabService.payLab(base: total, percent: pct, count: list.length);
                                await AccountsService.expenses.add({
                                  'amount': share,
                                  'category': 'حەقی تاقیگە',
                                  'kind': 'labPay',
                                  'note': '${list.length} نموونە',
                                  'date': Timestamp.now(),
                                  'month': monthKey(DateTime.now()),
                                  'createdAt': FieldValue.serverTimestamp(),
                                  'retainUntil': AppStore.retainUntilFromNow(),
                                });
                                if (context.mounted) _snack(context, tr('نێردرا ✓ حیسابی تاقیگە سفر بووەوە.'));
                                setState(() => _f = _load());
                              } catch (e) {
                                if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), Colors.red);
                              }
                            },
                      icon: const Icon(Icons.send, color: Colors.white),
                      label: Text(tr('ناردنی پارەی تاقیگە'), style: const TextStyle(color: Colors.white)),
                    ),
                  ],
                ]),
              ),
            ),
            for (final x in list)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Text('${x['code'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, color: _purple)),
                      const Spacer(),
                      Text(AppStore.formatTimestamp(x['resultsAt']), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ]),
                    for (final t in ((x['tests'] as List?) ?? const []).whereType<Map>())
                      Row(children: [Expanded(child: Text('• ${t['name']}')), Text(_m((t['price'] as num?) ?? 0))]),
                    const Divider(),
                    Row(children: [Expanded(child: Text(tr('کۆ'), style: const TextStyle(fontWeight: FontWeight.bold))), Text(_m((x['amount'] as num?) ?? 0))]),
                    const SizedBox(height: 4),
                    _split((x['amount'] as num?) ?? 0, pct, size: 13),
                  ]),
                ),
              ),
            if (history.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tr('پارە نێردراوەکان'), style: const TextStyle(fontWeight: FontWeight.bold)),
              for (final h in history)
                ListTile(
                  dense: true,
                  trailing: widget.manager && h['id'] != null
                      ? ManagerDeleteButton(
                          ref: LabService.payouts.doc(h['id'].toString()),
                          what: 'پارەی نێردراوی تاقیگە',
                          label: _m((h['share'] as num?) ?? 0),
                          onDone: () => setState(() => _f = _load()),
                        )
                      : null,
                  leading: const Icon(Icons.check_circle, color: _green),
                  title: Text(_m((h['share'] as num?) ?? 0)),
                  subtitle: Text(tr('{0} نموونە · {1}', [h['count'] ?? 0, AppStore.formatTimestamp(h['upTo'])])),
                ),
            ],
          ]),
        );
      },
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: Text(tr('حسابی تاقیگە')), backgroundColor: _purple, foregroundColor: Colors.white), body: body);
  }
}
