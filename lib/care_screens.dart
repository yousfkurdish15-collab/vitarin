// care_screens.dart — ڕووکاری فایلی چاودێری چالاک (پلان، دکتۆری پسپۆڕ، چارەسەر، فەحس، خشتەی ڕۆژانە)

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'app_store.dart';
import 'case_detail_screen.dart';
import 'care_service.dart';
import 'catalog.dart';
import 'firebase_service.dart';
import 'live_query.dart';
import 'media_widgets.dart';
import 'patient_extras.dart';
import 'tr.dart';
import 'manager_delete.dart';

const Color _teal = Color(0xFF2C7A7B);

Map<String, String> get careKinds => {
      'cannula': tr('دەرمان بە کانیولا'),
      'injection': tr('دەرزی لێدان'),
      'dressing': tr('تەداوی / پێچانەوەی برین'),
    };

String _hm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

// ================================================================ تێبینی + وێنە
class NoteWithPhotos extends StatefulWidget {
  final TextEditingController controller;
  final List<Uint8List> photos;
  final String label;
  const NoteWithPhotos({super.key, required this.controller, required this.photos, required this.label});

  @override
  State<NoteWithPhotos> createState() => _NoteWithPhotosState();
}

class _NoteWithPhotosState extends State<NoteWithPhotos> {
  Future<void> _add(ImageSource source) async {
    final b = await pickSmallImage(context, source: source);
    if (b != null && mounted) setState(() => widget.photos.add(b));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: widget.controller,
          maxLines: 3,
          minLines: 2,
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon: const Icon(Icons.edit_note, color: _teal),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var i = 0; i < widget.photos.length; i++)
              Stack(
                children: [
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(widget.photos[i], width: 60, height: 60, fit: BoxFit.cover)),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: InkWell(
                      onTap: () => setState(() => widget.photos.removeAt(i)),
                      child: const CircleAvatar(radius: 10, backgroundColor: Colors.red, child: Icon(Icons.close, size: 12, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            IconButton(icon: const Icon(Icons.camera_alt, color: _teal), tooltip: tr('کامێرا'), onPressed: () => _add(ImageSource.camera)),
            IconButton(icon: const Icon(Icons.photo_library, color: _teal), tooltip: tr('گەلەری'), onPressed: () => _add(ImageSource.gallery)),
          ],
        ),
      ],
    );
  }
}

// ================================================================ پانێڵی دوای واسڵ: پلانی هێشتنەوەی فایل بە چالاکی
class CarePlanScreen extends StatefulWidget {
  final Map<String, dynamic> caseData;
  final String staffName;
  const CarePlanScreen({super.key, required this.caseData, required this.staffName});

  @override
  State<CarePlanScreen> createState() => _CarePlanScreenState();
}

class _CarePlanScreenState extends State<CarePlanScreen> {
  bool _useTreatment = true;
  bool _useDoctor = false;
  String _kind = 'cannula';
  final List<Map<String, TextEditingController>> _meds = [];
  final List<TimeOfDay> _times = [const TimeOfDay(hour: 8, minute: 0)];
  final _days = TextEditingController(text: '3');
  late DateTime _start;
  final _treatmentNote = TextEditingController();
  final List<Uint8List> _treatmentPhotos = [];
  final _doctorSearch = TextEditingController();
  Map<String, dynamic>? _doctor;
  final _doctorNote = TextEditingController();
  final List<Uint8List> _doctorPhotos = [];
  final _generalNote = TextEditingController();
  final List<Uint8List> _generalPhotos = [];
  late final Future<List<Map<String, dynamic>>> _doctors = CareService.specialists();
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, now.day + 1);
    final c = widget.caseData;
    // درێژکردنەوە: پلانی پێشوو پڕ دەکرێتەوە
    final old = c['carePlan'] is Map ? Map<String, dynamic>.from(c['carePlan'] as Map) : null;
    if (old != null) {
      _kind = careKinds.containsKey(old['kind']) ? old['kind'].toString() : _kind;
      final t = ((old['times'] as List?) ?? const []).map((e) => e.toString()).toList();
      if (t.isNotEmpty) {
        _times
          ..clear()
          ..addAll(t.map((s) => TimeOfDay(hour: int.tryParse(s.split(':').first) ?? 8, minute: int.tryParse(s.split(':').last) ?? 0)));
      }
      for (final m in ((old['items'] as List?) ?? const []).whereType<Map>()) {
        _meds.add({'name': TextEditingController(text: (m['name'] ?? '').toString()), 'dose': TextEditingController(text: (m['dose'] ?? '').toString())});
      }
    }
    if ((c['careDoctorUid'] ?? '').toString().isNotEmpty) {
      _useDoctor = true;
      _doctor = {'uid': c['careDoctorUid'], 'name': c['careDoctorName'] ?? ''};
    }
    if (_meds.isEmpty) _addMed();
  }

  void _addMed() => setState(() => _meds.add({'name': TextEditingController(), 'dose': TextEditingController()}));

  void _submit() {
    final days = int.tryParse(AppStore.normalizeDigits(_days.text)) ?? 0;
    if (!_useTreatment && !_useDoctor) {
      setState(() => _error = tr('لانیکەم یەکێک لە بەشەکان هەڵبژێرە'));
      return;
    }
    if (_useTreatment && (days < 1 || days > 60)) {
      setState(() => _error = tr('ژمارەی ڕۆژ دەبێت لە نێوان ١ و ٦٠ بێت'));
      return;
    }
    if (_useTreatment && _times.isEmpty) {
      setState(() => _error = tr('لانیکەم یەک کات دیاری بکە'));
      return;
    }
    if (_useDoctor && _doctor == null) {
      setState(() => _error = tr('تکایە دکتۆری پسپۆڕ هەڵبژێرە'));
      return;
    }
    final times = [..._times]..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    final items = _meds
        .where((m) => m['name']!.text.trim().isNotEmpty)
        .map((m) => {'name': m['name']!.text.trim(), 'dose': m['dose']!.text.trim()})
        .toList();
    final plan = <String, dynamic>{
      'status': 'requested',
      'useTreatment': _useTreatment,
      'useDoctor': _useDoctor,
      if (_useTreatment) ...{
        'kind': _kind,
        'items': items,
        'times': times.map(_hm).toList(),
        'days': days,
        'startDay': Timestamp.fromDate(_start),
        'treatmentNote': _treatmentNote.text.trim(),
      },
      if (_useDoctor) ...{
        'doctorUid': _doctor!['uid'],
        'doctorName': _doctor!['name'],
        'doctorNote': _doctorNote.text.trim(),
      },
      'generalNote': _generalNote.text.trim(),
      'byUid': FirebaseService.currentUid ?? '',
      'byName': widget.staffName,
      'createdAt': Timestamp.now(),
    };
    final photos = <Map<String, dynamic>>[
      for (final b in _treatmentPhotos) {'section': 'treatment', 'bytes': b},
      for (final b in _doctorPhotos) {'section': 'doctor', 'bytes': b},
      for (final b in _generalPhotos) {'section': 'general', 'bytes': b},
    ];
    Navigator.pop(context, {'plan': plan, 'photos': photos});
  }

  Widget _box({required String title, required IconData icon, required bool value, required ValueChanged<bool> onChanged, required List<Widget> children}) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: value ? _teal : Colors.grey.shade300, width: value ? 2 : 1)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckboxListTile(
              value: value,
              activeColor: _teal,
              contentPadding: EdgeInsets.zero,
              secondary: Icon(icon, color: _teal),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              onChanged: (v) => onChanged(v ?? false),
            ),
            if (value) ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('هێشتنەوەی فایل بە چالاکی')), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(tr('ئەم داواکارییە دەچێت بۆ بەڕێوەبەر. دوای ڕەزامەندی، فایلەکە چالاک دەمێنێت.'), style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),

          // ١. چارەسەری چەند ڕۆژە
          _box(
            title: tr('نەخۆش بۆ چەند ڕۆژێک پێویستی بە ستافە (تەواوکردنی ژەمی دەرمان)'),
            icon: Icons.medication_liquid,
            value: _useTreatment,
            onChanged: (v) => setState(() => _useTreatment = v),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in careKinds.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: _kind == e.key,
                      selectedColor: const Color(0xFFB2F5EA),
                      onSelected: (_) => setState(() => _kind = e.key),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(tr('دەرمانەکان'), style: const TextStyle(fontWeight: FontWeight.bold)),
              for (var i = 0; i < _meds.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(controller: _meds[i]['name'], decoration: InputDecoration(labelText: tr('ناوی دەرمان'), border: const OutlineInputBorder(), isDense: true)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(controller: _meds[i]['dose'], decoration: InputDecoration(labelText: tr('بڕ'), border: const OutlineInputBorder(), isDense: true)),
                      ),
                      IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.red), onPressed: () => setState(() => _meds.removeAt(i))),
                    ],
                  ),
                ),
              TextButton.icon(onPressed: _addMed, icon: const Icon(Icons.add, color: _teal), label: Text(tr('زیادکردنی دەرمان'), style: const TextStyle(color: _teal))),
              const SizedBox(height: 4),
              Text(tr('کاتەکانی ڕۆژانە ({0} جار لە ڕۆژێکدا)', [_times.length]), style: const TextStyle(fontWeight: FontWeight.bold)),
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < _times.length; i++)
                    InputChip(
                      label: Text(_hm(_times[i])),
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: _times[i]);
                        if (t != null) setState(() => _times[i] = t);
                      },
                      onDeleted: () => setState(() => _times.removeAt(i)),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add_alarm, size: 18, color: _teal),
                    label: Text(tr('کاتێکی تر')),
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 0));
                      if (t != null) setState(() => _times.add(t));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _days,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: tr('بۆ چەند ڕۆژ؟'), border: const OutlineInputBorder(), isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event, color: _teal),
                      label: Text(tr('لە {0}', [AppStore.formatDay(Timestamp.fromDate(_start))])),
                      onPressed: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(context: context, initialDate: _start, firstDate: DateTime(now.year, now.month, now.day), lastDate: now.add(const Duration(days: 60)));
                        if (d != null) setState(() => _start = DateTime(d.year, d.month, d.day));
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              NoteWithPhotos(controller: _treatmentNote, photos: _treatmentPhotos, label: tr('تێبینی زیادە (چارەسەر)')),
            ],
          ),

          // ٢. عەمەلیات / کۆنێکت بە دکتۆری پسپۆڕ
          _box(
            title: tr('عەمەلیات / کۆنێکت بە دکتۆری پسپۆڕ'),
            icon: Icons.medical_information,
            value: _useDoctor,
            onChanged: (v) => setState(() => _useDoctor = v),
            children: [
              if (_doctor != null)
                Card(
                  color: const Color(0xFFE6FFFA),
                  child: ListTile(
                    leading: const Icon(Icons.verified_user, color: _teal),
                    title: Text(tr('د. {0}', [_doctor!['name']])),
                    trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _doctor = null)),
                  ),
                )
              else ...[
                TextField(
                  controller: _doctorSearch,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: tr('ناوی دکتۆرەکە بنووسە'), prefixIcon: const Icon(Icons.search), border: const OutlineInputBorder(), isDense: true),
                ),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _doctors,
                  builder: (context, snap) {
                    if (snap.hasError) return Text(tr('هەڵە: {0}', [snap.error]), style: const TextStyle(color: Colors.red));
                    if (!snap.hasData) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
                    final q = _doctorSearch.text.trim();
                    final list = snap.data!.where((d) => q.isEmpty || d['name'].toString().contains(q)).toList();
                    if (list.isEmpty) return Padding(padding: const EdgeInsets.all(8), child: Text(tr('هیچ دکتۆرێکی پسپۆڕ بەم ناوە تۆمار نەکراوە.')));
                    return Column(
                      children: [
                        for (final d in list.take(8))
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.person, color: _teal),
                            title: Text(tr('د. {0}', [d['name']])),
                            subtitle: d['resident'] == true ? Text(tr('دکتۆری نیشتەجێی خولاوە')) : null,
                            onTap: () => setState(() => _doctor = d),
                          ),
                      ],
                    );
                  },
                ),
              ],
              const SizedBox(height: 8),
              NoteWithPhotos(controller: _doctorNote, photos: _doctorPhotos, label: tr('تێبینی (عەمەلیات و چاودێری)')),
            ],
          ),

          // ٣. تێبینی گشتی بۆ بەڕێوەبەر
          Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: NoteWithPhotos(controller: _generalNote, photos: _generalPhotos, label: tr('تێبینی گشتی بۆ بەڕێوەبەر')),
            ),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.all(8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 50)),
            onPressed: _submit,
            icon: const Icon(Icons.send, color: Colors.white),
            label: Text(tr('ناردنی داواکاری بۆ بەڕێوەبەر و داخستنی سەردان'), style: const TextStyle(color: Colors.white)),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

// ================================================================ پیشاندانی پلان (بەڕێوەبەر، دکتۆر، ستاف)
String planSummary(Map<String, dynamic> plan) {
  final lines = <String>[];
  if (plan['useTreatment'] == true) {
    lines.add('${careKinds[plan['kind']] ?? ''} · ${tr('{0} ڕۆژ', [plan['days'] ?? 0])} · ${tr('لە {0}', [AppStore.formatDay(plan['startDay'])])}');
    lines.add(tr('کاتەکان: {0}', [((plan['times'] as List?) ?? const []).join('  ')]));
    final items = asMapList(plan['items']);
    if (items.isNotEmpty) lines.add('💊 ${items.map((m) => '${m['name']} ${m['dose'] ?? ''}'.trim()).join('، ')}');
    if ((plan['treatmentNote'] ?? '').toString().isNotEmpty) lines.add('📝 ${plan['treatmentNote']}');
  }
  if (plan['useDoctor'] == true) {
    lines.add('🩺 ${tr('د. {0}', [plan['doctorName'] ?? ''])}');
    if ((plan['doctorNote'] ?? '').toString().isNotEmpty) lines.add('📝 ${plan['doctorNote']}');
  }
  if ((plan['generalNote'] ?? '').toString().isNotEmpty) lines.add('🗒 ${plan['generalNote']}');
  lines.add(tr('لەلایەن: {0} · {1}', [plan['byName'] ?? '', AppStore.formatTimestamp(plan['createdAt'])]));
  return lines.join('\n');
}

class CarePhotosView extends StatelessWidget {
  final String caseId;
  const CarePhotosView({super.key, required this.caseId});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.photosOf(caseId).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in docs)
                if (d.data()['image'] is Blob)
                  InkWell(
                    onTap: () => showImageFull(context, (d.data()['image'] as Blob).bytes),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.memory((d.data()['image'] as Blob).bytes, width: 64, height: 64, fit: BoxFit.cover),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

// کارتی پلان: داواکاری (بۆ بەڕێوەبەر: ڕەزامەندی/ڕەتکردنەوە) یان پلانی چالاک
class CarePlanCard extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool isManager;
  final Future<void> Function(Future<void> Function() action, String success) run;
  final VoidCallback onReject;
  const CarePlanCard({super.key, required this.caseId, required this.c, required this.isManager, required this.run, required this.onReject});

  @override
  Widget build(BuildContext context) {
    final plan = c['carePlan'] is Map ? Map<String, dynamic>.from(c['carePlan'] as Map) : null;
    if (plan == null) return const SizedBox.shrink();
    final pending = c['followUpRequested'] == true && plan['status'] == 'requested';
    final slots = CareService.slotsOf(plan);
    return Card(
      color: pending ? const Color(0xFFFFF3CD) : const Color(0xFFE6FFFA),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(pending ? Icons.mark_email_unread : Icons.monitor_heart, color: pending ? Colors.orange : _teal),
              const SizedBox(width: 6),
              Expanded(
                child: Text(pending ? tr('📩 داواکاری هێشتنەوەی فایل بە چالاکی') : tr('فایلی چاودێری چالاک'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ]),
            const SizedBox(height: 6),
            Text(planSummary(plan)),
            if (!pending && slots.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(tr('کۆتا کات: {0}', [AppStore.formatDate(slots.last)]), style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ),
            if ((c['careDoctorName'] ?? '').toString().isNotEmpty && !pending)
              Text(tr('🩺 پەیوەست بە د. {0}', [c['careDoctorName']]), style: const TextStyle(fontWeight: FontWeight.bold)),
            CarePhotosView(caseId: caseId),
            if (isManager && pending) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () => run(() => CareService.approvePlan(caseId, c), tr('فایلەکە بە چالاکی دەمێنێتەوە ✓')),
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: Text(tr('ڕەزامەندی'), style: const TextStyle(color: Colors.white)),
                ),
                OutlinedButton.icon(
                  onPressed: onReject,
                  icon: const Icon(Icons.close, color: Colors.red),
                  label: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: Colors.red)),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

// ================================================================ چارەسەرەکان + ژەمە دراوەکان
class CareTreatmentSection extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool isManager;
  final bool isDoctor;
  final String myName;
  final String? visitId; // ستاف لە کاتی سەرداندا: دوگمەی «درا»
  const CareTreatmentSection({super.key, required this.caseId, required this.c, this.isManager = false, this.isDoctor = false, this.myName = '', this.visitId});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.treatmentsOf(caseId).snapshots(),
      builder: (context, snap) {
        final all = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
          ..sort((a, b) {
            final ta = a.data()['createdAt'];
            final tb = b.data()['createdAt'];
            if (ta is! Timestamp) return -1;
            if (tb is! Timestamp) return 1;
            return tb.compareTo(ta);
          });
        if (all.isEmpty && !isDoctor) return const SizedBox.shrink();
        QueryDocumentSnapshot<Map<String, dynamic>>? current;
        for (final d in all) {
          if (d.data()['status'] == 'approved') {
            current = d;
            break;
          }
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.medication, color: _teal),
                  const SizedBox(width: 6),
                  Expanded(child: Text(tr('چارەسەرەکان'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _teal))),
                  if (isDoctor)
                    TextButton.icon(
                      onPressed: () => _editDialog(context, current?.data()),
                      icon: const Icon(Icons.edit, color: _teal),
                      label: Text(tr('گۆڕینی چارەسەر'), style: const TextStyle(color: _teal)),
                    ),
                ]),
                if (current == null)
                  Text(tr('هێشتا هیچ چارەسەرێکی پەسەندکراو نییە.'), style: const TextStyle(color: Colors.grey))
                else ...[
                  Text(tr('ئێستا: لەلایەن {0} · پەسەند کرا {1}', [current.data()['byName'] ?? '', AppStore.formatTimestamp(current.data()['approvedAt'])]),
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  for (final m in asMapList(current.data()['items']))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.circle, size: 10, color: _teal),
                      title: Text('${m['name']} ${m['dose'] ?? ''}'),
                      trailing: visitId == null
                          ? null
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await CareService.recordDose(caseId: caseId, visitId: visitId!, treatmentId: current!.id, item: m, staffName: myName);
                                  messenger.showSnackBar(SnackBar(content: Text(tr('تۆمار کرا ✓')), backgroundColor: Colors.green));
                                } catch (e) {
                                  messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
                                }
                              },
                              child: Text(tr('✓ درا'), style: const TextStyle(color: Colors.white)),
                            ),
                    ),
                  if ((current.data()['note'] ?? '').toString().isNotEmpty) Text('📝 ${current.data()['note']}'),
                ],
                // داواکارییە چاوەڕوانەکانی دکتۆر
                for (final d in all.where((d) => d.data()['status'] == 'pending'))
                  Card(
                    color: const Color(0xFFFFF3CD),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('📩 چارەسەری نوێ لە د. {0} — چاوەڕێی ڕەزامەندی', [d.data()['byName'] ?? '']), style: const TextStyle(fontWeight: FontWeight.bold)),
                          for (final m in asMapList(d.data()['items'])) Text('• ${m['name']} ${m['dose'] ?? ''}'),
                          if (d.data()['schedule'] is Map) Text('⏰ ${planSummary({'useTreatment': true, ...Map<String, dynamic>.from(d.data()['schedule'] as Map)}).split('\n').take(2).join('\n')}'),
                          if ((d.data()['note'] ?? '').toString().isNotEmpty) Text('📝 ${d.data()['note']}'),
                          if (isManager)
                            Wrap(spacing: 8, children: [
                              TextButton(
                                onPressed: () => CareService.decideTreatment(caseId, d.id, true,
                                    patientName: (c['patientName'] ?? '').toString(),
                                    doctorUid: (d.data()['byUid'] ?? '').toString(),
                                    treatment: d.data(),
                                    caseData: c),
                                child: Text(tr('ڕەزامەندی'), style: const TextStyle(color: Colors.green)),
                              ),
                              TextButton(
                                onPressed: () => CareService.decideTreatment(caseId, d.id, false,
                                    patientName: (c['patientName'] ?? '').toString(), doctorUid: (d.data()['byUid'] ?? '').toString()),
                                child: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: Colors.red)),
                              ),
                            ]),
                        ],
                      ),
                    ),
                  ),
                // مێژووی چارەسەرەکان
                if (all.length > 1)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(tr('مێژووی گۆڕانکارییەکان ({0})', [all.length])),
                    children: [
                      for (final d in all)
                        ListTile(
                          dense: true,
                          title: Text(asMapList(d.data()['items']).map((m) => '${m['name']} ${m['dose'] ?? ''}'.trim()).join('، ')),
                          subtitle: Text('${d.data()['byName'] ?? ''} · ${AppStore.formatTimestamp(d.data()['createdAt'])} · ${_statusLabel(d.data()['status'])}'),
                        ),
                    ],
                  ),
                _DosesList(caseId: caseId),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _statusLabel(dynamic s) => switch (s) {
        'approved' => tr('ئێستا'),
        'pending' => tr('چاوەڕوان'),
        'rejected' => tr('ڕەتکرایەوە'),
        _ => tr('گۆڕدرا'),
      };

  void _editDialog(BuildContext context, Map<String, dynamic>? current) {
    final rows = <Map<String, TextEditingController>>[
      for (final m in asMapList(current?['items']))
        {'name': TextEditingController(text: (m['name'] ?? '').toString()), 'dose': TextEditingController(text: (m['dose'] ?? '').toString())},
    ];
    if (rows.isEmpty) rows.add({'name': TextEditingController(), 'dose': TextEditingController()});
    final note = TextEditingController();
    bool saving = false;
    bool withSchedule = false;
    String kind = 'injection';
    final times = <TimeOfDay>[const TimeOfDay(hour: 9, minute: 0)];
    final days = TextEditingController(text: '3');
    final now0 = DateTime.now();
    DateTime start = DateTime(now0.year, now0.month, now0.day + 1);
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('گۆڕینی چارەسەر')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tr('زیاد یان کەم بکە. دوای ناردن دەچێت بۆ بەڕێوەبەر بۆ ڕەزامەندی.'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  for (var i = 0; i < rows.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(children: [
                        Expanded(flex: 3, child: TextField(controller: rows[i]['name'], decoration: InputDecoration(labelText: tr('ناوی دەرمان'), isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(flex: 2, child: TextField(controller: rows[i]['dose'], decoration: InputDecoration(labelText: tr('بڕ'), isDense: true))),
                        IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.red), onPressed: () => setD(() => rows.removeAt(i))),
                      ]),
                    ),
                  TextButton.icon(
                    onPressed: () => setD(() => rows.add({'name': TextEditingController(), 'dose': TextEditingController()})),
                    icon: const Icon(Icons.add),
                    label: Text(tr('زیادکردنی دەرمان')),
                  ),
                  // کاتەکانی ناردنی ستاف (ئارەزوومەندانە)
                  CheckboxListTile(
                    value: withSchedule,
                    contentPadding: EdgeInsets.zero,
                    activeColor: _teal,
                    title: Text(tr('دیاریکردنی کات و ڕۆژ بۆ ناردنی ستاف')),
                    onChanged: (v) => setD(() => withSchedule = v ?? false),
                  ),
                  if (withSchedule) ...[
                    Wrap(spacing: 6, children: [
                      for (final e in careKinds.entries)
                        ChoiceChip(label: Text(e.value), selected: kind == e.key, onSelected: (_) => setD(() => kind = e.key)),
                    ]),
                    Wrap(spacing: 6, children: [
                      for (var i = 0; i < times.length; i++)
                        InputChip(
                          label: Text(_hm(times[i])),
                          onPressed: () async {
                            final t = await showTimePicker(context: context, initialTime: times[i]);
                            if (t != null) setD(() => times[i] = t);
                          },
                          onDeleted: times.length > 1 ? () => setD(() => times.removeAt(i)) : null,
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add_alarm, size: 18),
                        label: Text(tr('کاتێکی تر')),
                        onPressed: () async {
                          final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 21, minute: 0));
                          if (t != null) setD(() => times.add(t));
                        },
                      ),
                    ]),
                    Row(children: [
                      Expanded(child: TextField(controller: days, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('بۆ چەند ڕۆژ؟'), isDense: true))),
                      TextButton(
                        onPressed: () async {
                          final n = DateTime.now();
                          final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(n.year, n.month, n.day), lastDate: n.add(const Duration(days: 60)));
                          if (d != null) setD(() => start = DateTime(d.year, d.month, d.day));
                        },
                        child: Text(tr('لە {0}', [AppStore.formatDay(Timestamp.fromDate(start))])),
                      ),
                    ]),
                  ],
                  TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: tr('تێبینی'), border: const OutlineInputBorder())),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: saving
                  ? null
                  : () async {
                      setD(() => saving = true);
                      try {
                        await CareService.proposeTreatment(
                          caseId: caseId,
                          patientName: (c['patientName'] ?? '').toString(),
                          items: rows
                              .where((r) => r['name']!.text.trim().isNotEmpty)
                              .map((r) => {'name': r['name']!.text.trim(), 'dose': r['dose']!.text.trim()})
                              .toList(),
                          note: note.text.trim(),
                          byName: myName,
                          schedule: withSchedule
                              ? {
                                  'kind': kind,
                                  'times': ([...times]..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute))).map(_hm).toList(),
                                  'days': (int.tryParse(AppStore.normalizeDigits(days.text)) ?? 1).clamp(1, 60),
                                  'startDay': Timestamp.fromDate(start),
                                }
                              : null,
                        );
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        setD(() => saving = false);
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e]))));
                        }
                      }
                    },
              child: Text(tr('ناردن بۆ بەڕێوەبەر'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _DosesList extends StatelessWidget {
  final String caseId;
  const _DosesList({required this.caseId});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.dosesOf(caseId).snapshots(),
      builder: (context, snap) {
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
          ..sort((a, b) {
            final ta = a.data()['givenAt'];
            final tb = b.data()['givenAt'];
            if (ta is! Timestamp) return -1;
            if (tb is! Timestamp) return 1;
            return tb.compareTo(ta);
          });
        if (docs.isEmpty) return const SizedBox.shrink();
        return ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: true,
          title: Text(tr('ژەمە دراوەکان ({0} جار)', [docs.length])),
          children: [
            for (final d in docs)
              ListTile(
                dense: true,
                leading: const Icon(Icons.check_circle, color: Colors.green, size: 18),
                title: Text('${d.data()['name']} ${d.data()['dose'] ?? ''}'),
                subtitle: Text('${AppStore.formatTimestamp(d.data()['givenAt'])} · ${d.data()['staffName'] ?? ''}'),
              ),
          ],
        );
      },
    );
  }
}

// ================================================================ داواکاری فەحس (دکتۆر ← بەڕێوەبەر)
class CareLabRequestsSection extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool isManager;
  final bool isDoctor;
  final String myName;
  const CareLabRequestsSection({super.key, required this.caseId, required this.c, this.isManager = false, this.isDoctor = false, this.myName = ''});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.labRequestsOf(caseId).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        if (docs.isEmpty && !isDoctor) return const SizedBox.shrink();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.biotech, color: _teal),
                  const SizedBox(width: 6),
                  Expanded(child: Text(tr('فەحسەکان'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _teal))),
                  if (isDoctor)
                    TextButton.icon(
                      onPressed: () => _requestDialog(context),
                      icon: const Icon(Icons.add, color: _teal),
                      label: Text(tr('داواکردنی فەحس'), style: const TextStyle(color: _teal)),
                    ),
                ]),
                if (docs.isEmpty) Text(tr('هیچ داواکارییەکی فەحس نییە.'), style: const TextStyle(color: Colors.grey)),
                for (final d in docs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(((d.data()['tests'] as List?) ?? const []).join('، ')),
                    subtitle: Text(
                      '${tr('بۆ {0}', [AppStore.formatTimestamp(d.data()['at'])])} · ${tr('د. {0}', [d.data()['byName'] ?? ''])}'
                      '${(d.data()['note'] ?? '').toString().isNotEmpty ? '\n📝 ${d.data()['note']}' : ''}'
                      '\n${switch (d.data()['status']) { 'approved' => tr('✓ پەسەند کرا — بۆ ستاف دەنێردرێت'), 'rejected' => tr('ڕەتکرایەوە'), _ => tr('چاوەڕێی ڕەزامەندی بەڕێوەبەر') }}',
                    ),
                    isThreeLine: true,
                    trailing: isManager && d.data()['status'] == 'pending'
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              icon: const Icon(Icons.check_circle, color: Colors.green),
                              tooltip: tr('ڕەزامەندی'),
                              onPressed: () => _decide(context, d, true),
                            ),
                            IconButton(
                              icon: const Icon(Icons.cancel, color: Colors.red),
                              tooltip: tr('ڕەتکردنەوە'),
                              onPressed: () => _decide(context, d, false),
                            ),
                          ])
                        : (d.data()['labCaseId'] != null && (isManager || isDoctor)
                            ? IconButton(
                                icon: const Icon(Icons.open_in_new, color: _teal),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CaseDetailScreen(caseId: d.data()['labCaseId'].toString(), viewer: isManager ? CaseViewer.manager : CaseViewer.doctor),
                                  ),
                                ),
                              )
                            : null),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _decide(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> d, bool approve) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await CareService.decideLab(caseId, d.id, d.data(), c, approve);
      messenger.showSnackBar(SnackBar(
        content: Text(approve ? tr('پەسەند کرا ✓ فایلی تاقیگە دروست کرا؛ لە بەشی «نوێ» بینێرە بۆ ستاف.') : tr('ڕەتکرایەوە')),
        backgroundColor: approve ? Colors.green : Colors.orange,
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
    }
  }

  void _requestDialog(BuildContext context) {
    final tests = TextEditingController();
    final note = TextEditingController();
    DateTime? at;
    bool saving = false;
    String? error;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('داواکردنی فەحس')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: tests,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: tr('ناوی فەحسەکان (هەر یەکە لە دێڕێک)'), border: const OutlineInputBorder()),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule, color: _teal),
                  title: Text(at == null ? tr('کات و بەرواری وەرگرتنی نموونە') : AppStore.formatDate(at!)),
                  onTap: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(context: context, initialDate: now.add(const Duration(days: 1)), firstDate: now, lastDate: now.add(const Duration(days: 60)));
                    if (d == null || !context.mounted) return;
                    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
                    if (t == null) return;
                    setD(() => at = DateTime(d.year, d.month, d.day, t.hour, t.minute));
                  },
                ),
                TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: tr('تێبینی'), border: const OutlineInputBorder())),
                if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: saving
                  ? null
                  : () async {
                      final list = tests.text.split(RegExp(r'[\n،,]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                      if (list.isEmpty || at == null) {
                        setD(() => error = tr('ناوی فەحس و کات پێویستن'));
                        return;
                      }
                      setD(() => saving = true);
                      try {
                        await CareService.requestLab(
                            caseId: caseId, patientName: (c['patientName'] ?? '').toString(), tests: list, at: at!, note: note.text.trim(), byName: myName);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        setD(() {
                          saving = false;
                          error = tr('هەڵە: {0}', [e]);
                        });
                      }
                    },
              child: Text(tr('ناردن بۆ بەڕێوەبەر'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر: خشتەی فایلە چالاکەکان (ئەمڕۆ و سبەی)
class ActiveCareScheduleScreen extends StatelessWidget {
  const ActiveCareScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('خشتەی فایلە چالاکەکان')), centerTitle: true),
      body: LiveQuery(
        create: CareService.streamActiveCare,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final rows = <(String, Map<String, dynamic>, DateTime)>[];
          for (final d in snap.data!.docs) {
            for (final s in CareService.pendingSlots(d.data())) {
              rows.add((d.id, d.data(), s));
            }
          }
          rows.sort((a, b) => a.$3.compareTo(b.$3));
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(tr('ئەو کاتانەی ئەمڕۆ و سبەی هێشتا ستافیان بۆ نەنێردراوە. لێی بدە و بینێرە بۆ ستافی خەفەر.'), style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              if (rows.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(tr('هەموو کاتەکان نێردراون ✓'), textAlign: TextAlign.center)),
              for (final r in rows)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.alarm, color: Colors.orange),
                    title: Text('${r.$2['patientName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${AppStore.formatDate(r.$3)}\n${careKinds[(r.$2['carePlan'] as Map?)?['kind']] ?? ''}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.send, color: _teal),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: r.$1, viewer: CaseViewer.manager, suggestedAppointment: r.$3)),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// دوگمەی خشتە لە شریتی سەرەوەی بەڕێوەبەر (ژمارەی کاتە نەنێردراوەکان)
class ActiveCareButton extends StatelessWidget {
  const ActiveCareButton({super.key});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: CareService.streamActiveCare,
      builder: (context, snap) {
        var count = 0;
        for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
          count += CareService.pendingSlots(d.data()).length;
        }
        return IconButton(
          tooltip: tr('خشتەی فایلە چالاکەکان'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActiveCareScheduleScreen())),
          icon: Badge(isLabelVisible: count > 0, label: Text('$count'), child: const Icon(Icons.event_available)),
        );
      },
    );
  }
}

// ================================================================ دکتۆری پسپۆڕ: فایلە پەیوەستەکان
class DoctorCasesList extends StatelessWidget {
  final UserAccount account;
  const DoctorCasesList({super.key, required this.account});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.streamDoctorCases(account.uid),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
        final docs = snap.data!.docs.where((d) {
          final until = d.data()['doctorUntil'];
          if (until is Timestamp && DateTime.now().isAfter(until.toDate())) {
            CareService.endDoctorAccessIfExpired(d.id, d.data());
            return false;
          }
          return true;
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 48)),
              onPressed: () => _addPatientDialog(context),
              icon: const Icon(Icons.person_add, color: Colors.white),
              label: Text(tr('زیادکردنی نەخۆش'), style: const TextStyle(color: Colors.white, fontSize: 15)),
            ),
            _MyLinkRequests(doctorUid: account.uid),
            const SizedBox(height: 8),
            if (docs.isEmpty)
              Padding(padding: const EdgeInsets.all(24), child: Text(tr('هیچ فایلێکی نەخۆش بە تۆوە پەیوەست نەکراوە.'), textAlign: TextAlign.center)),
            for (final d in docs)
              Card(
                child: ListTile(
                  leading: Icon(
                    d.data()['lastAlertAt'] is Timestamp && DateTime.now().difference((d.data()['lastAlertAt'] as Timestamp).toDate()).inHours < 24
                        ? Icons.warning_amber
                        : (d.data()['type'] == 'lab' ? Icons.science : Icons.monitor_heart),
                    color: d.data()['lastAlertAt'] is Timestamp && DateTime.now().difference((d.data()['lastAlertAt'] as Timestamp).toDate()).inHours < 24 ? Colors.red : _teal,
                  ),
                  title: Text('${d.data()['patientName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  subtitle: Text('${d.data()['service'] ?? ''}'
                      '${(d.data()['age'] ?? '').toString().isNotEmpty ? ' · ${tr('تەمەن: {0}', [d.data()['age']])}' : ''}'
                      '${d.data()['doctorUntil'] is Timestamp ? '\n${tr('داخرا؛ تا {0} دەیبینیت', [AppStore.formatTimestamp(d.data()['doctorUntil'])])}' : ''}'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => DoctorPatientScreen(caseId: d.id, account: account)),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

extension _DoctorAdd on DoctorCasesList {
  void _addPatientDialog(BuildContext context) {
    final phone = TextEditingController();
    final note = TextEditingController();
    String? error;
    bool saving = false;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('زیادکردنی نەخۆش')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('ئەو ژمارە مۆبایلەی نەخۆشەکە پێی لە ئەپەکە تۆمار بووە. داواکارییەکە دەچێت بۆ بەڕێوەبەر.'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 8),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('ژمارەی مۆبایلی نەخۆش (07XXXXXXXXX)'), border: const OutlineInputBorder(), errorText: error),
              ),
              const SizedBox(height: 8),
              TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: tr('تێبینی (حاڵەتی نەخۆش)'), border: const OutlineInputBorder())),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: saving
                  ? null
                  : () async {
                      if (!AppStore.isValidPhone(phone.text)) {
                        setD(() => error = tr('ژمارەکە دروست نییە'));
                        return;
                      }
                      setD(() => saving = true);
                      try {
                        await CareService.requestPatientLink(phone: phone.text, note: note.text.trim(), doctorName: account.name);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        setD(() {
                          saving = false;
                          error = tr('هەڵە: {0}', [e]);
                        });
                      }
                    },
              child: Text(tr('ناردن بۆ بەڕێوەبەر'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyLinkRequests extends StatelessWidget {
  final String doctorUid;
  const _MyLinkRequests({required this.doctorUid});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.streamMyLinks(doctorUid),
      builder: (context, snap) {
        final docs = (snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]).where((d) => d.data()['status'] != 'approved').toList();
        if (docs.isEmpty) return const SizedBox.shrink();
        return Column(
          children: [
            for (final d in docs)
              Card(
                color: d.data()['status'] == 'rejected' ? Colors.red.shade50 : const Color(0xFFFFF3CD),
                child: ListTile(
                  dense: true,
                  leading: Icon(d.data()['status'] == 'rejected' ? Icons.block : Icons.hourglass_top, color: Colors.orange),
                  title: Text('${d.data()['phone'] ?? ''}'),
                  subtitle: Text(d.data()['status'] == 'rejected'
                      ? tr('ڕەتکرایەوە{0}', [(d.data()['reason'] ?? '').toString().isNotEmpty ? ': ${d.data()['reason']}' : ''])
                      : tr('چاوەڕێی ڕەزامەندی بەڕێوەبەر')),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ================================================================ بەڕێوەبەر: داواکارییەکانی زیادکردنی نەخۆش لەلایەن دکتۆرەوە
class DoctorLinkRequestsButton extends StatelessWidget {
  const DoctorLinkRequestsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: CareService.streamPendingLinks,
      builder: (context, snap) {
        final count = snap.data?.docs.length ?? 0;
        return IconButton(
          tooltip: tr('داواکاری دکتۆرەکان'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorLinkRequestsScreen())),
          icon: Badge(isLabelVisible: count > 0, label: Text('$count'), child: const Icon(Icons.person_add_alt_1)),
        );
      },
    );
  }
}

class DoctorLinkRequestsScreen extends StatelessWidget {
  const DoctorLinkRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('داواکاری دکتۆرەکان')), centerTitle: true),
      body: LiveQuery(
        create: CareService.streamPendingLinks,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final docs = snap.data!.docs;
          if (docs.isEmpty) return Center(child: Text(tr('هیچ داواکارییەکی چاوەڕوان نییە'), style: const TextStyle(color: Colors.grey)));
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [for (final d in docs) _LinkRequestCard(id: d.id, link: d.data())],
          );
        },
      ),
    );
  }
}

class _LinkRequestCard extends StatefulWidget {
  final String id;
  final Map<String, dynamic> link;
  const _LinkRequestCard({required this.id, required this.link});

  @override
  State<_LinkRequestCard> createState() => _LinkRequestCardState();
}

class _LinkRequestCardState extends State<_LinkRequestCard> {
  late final Future<Map<String, dynamic>?> _patient = CareService.findPatientByPhone((widget.link['phone'] ?? '').toString());
  bool _busy = false;

  Future<void> _do(Future<void> Function() f, String ok) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await f();
      messenger.showSnackBar(SnackBar(content: Text(ok), backgroundColor: Colors.green));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.link;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FutureBuilder<Map<String, dynamic>?>(
          future: _patient,
          builder: (context, snap) {
            final p = snap.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('د. {0} داوای پەیوەستکردنی ئەم نەخۆشە دەکات:', [l['doctorName'] ?? '']), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('📱 ${l['phone'] ?? ''}'),
                if (snap.connectionState != ConnectionState.done)
                  const LinearProgressIndicator()
                else if (p == null)
                  Text(tr('⚠️ هیچ نەخۆشێک بەم ژمارەیە لە ئەپەکە تۆمار نەبووە.'), style: const TextStyle(color: Colors.red))
                else
                  Text(tr('👤 {0} · تەمەن: {1}', [p['name'] ?? '', p['age'] ?? '-'])),
                if ((l['note'] ?? '').toString().isNotEmpty) Text('📝 ${l['note']}'),
                Text(AppStore.formatTimestamp(l['createdAt']), style: const TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: _busy || p == null ? null : () => _do(() => CareService.approveLink(widget.id, l, p), tr('پەیوەست کرا ✓')),
                    icon: const Icon(Icons.check, color: Colors.white),
                    label: Text(tr('ڕەزامەندی'), style: const TextStyle(color: Colors.white)),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _do(() => CareService.rejectLink(widget.id, l, reason: p == null ? 'ژمارەکە تۆمار نەکراوە' : ''), tr('ڕەتکرایەوە')),
                    icon: const Icon(Icons.close, color: Colors.red),
                    label: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: Colors.red)),
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ================================================================ نەخۆش: دکتۆرەکانم (لە پرۆفایل)
class MyDoctorsSection extends StatelessWidget {
  final String patientUid;
  const MyDoctorsSection({super.key, required this.patientUid});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.streamMyDoctorsAsPatient(patientUid),
      builder: (context, snap) {
        final names = <String>{};
        for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
          final n = (d.data()['careDoctorName'] ?? '').toString();
          if (n.isNotEmpty && (d.data()['careDoctorAccessUid'] ?? '').toString().isNotEmpty) names.add(n);
        }
        if (names.isEmpty) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: CircleAvatar(backgroundColor: _teal.withValues(alpha: 0.12), child: const Icon(Icons.medical_information, color: _teal)),
            title: Text(tr('دکتۆرەکانم'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(names.map((n) => tr('د. {0}', [n])).join('\n')),
          ),
        );
      },
    );
  }
}

// ================================================================ مێژووی نەخۆش: هەموو فایلە پێشووەکان بە کات و بەروار
// ستافی سەردان (لە کاتی سەرداندا)، دکتۆری پەیوەستکراو، بەڕێوەبەر و ئادمین. هەر فایلێک بە جیا دەکرێتەوە.
class PatientHistorySection extends StatelessWidget {
  final String patientUid;
  final String currentCaseId;
  final CaseViewer viewer;
  final UserAccount? staffAccount;
  final String subjectKey; // ئەندامی خێزان: تەنها فایلەکانی هەمان کەس
  const PatientHistorySection({super.key, required this.patientUid, required this.currentCaseId, required this.viewer, this.staffAccount, this.subjectKey = 'self'});

  @override
  Widget build(BuildContext context) {
    if (patientUid.isEmpty) return const SizedBox.shrink();
    return LiveQuery(
      create: () => CareService.streamPatientHistory(patientUid),
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
            .where((d) => d.id != currentCaseId && (d.data()['subjectKey'] ?? 'self') == subjectKey && d.data()['cancelledByPatient'] != true)
            .toList()
          ..sort((a, b) {
            final ta = a.data()['createdAt'];
            final tb = b.data()['createdAt'];
            if (ta is! Timestamp) return -1;
            if (tb is! Timestamp) return 1;
            return tb.compareTo(ta);
          });
        if (docs.isEmpty) return const SizedBox.shrink();
        return Card(
          child: ExpansionTile(
            leading: const Icon(Icons.history_edu, color: _teal),
            title: Text(tr('📚 مێژووی نەخۆش ({0} فایلی پێشوو)', [docs.length]), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(tr('فایلە کۆنەکان بە کات و بەروار؛ بۆ بینین لێیان بدە'), style: const TextStyle(fontSize: 12)),
            children: [
              for (final d in docs)
                ListTile(
                  dense: true,
                  leading: Icon(
                    d.data()['type'] == 'lab' ? Icons.science : (d.data()['type'] == 'doctor' ? Icons.medical_information : Icons.folder),
                    color: _teal,
                  ),
                  title: Text((d.data()['service'] ?? '').toString()),
                  subtitle: Text(
                    '${tr('کرایەوە: {0}', [AppStore.formatTimestamp(d.data()['createdAt'])])}'
                    '${d.data()['lastVisitAt'] is Timestamp ? '\n${tr('دوایین سەردان: {0}', [AppStore.formatTimestamp(d.data()['lastVisitAt'])])}' : ''}'
                    '${(d.data()['careDoctorName'] ?? '').toString().isNotEmpty ? '\n${tr('🩺 پەیوەست بە د. {0}', [d.data()['careDoctorName']])}' : ''}'
                    '${(d.data()['doctorSummary'] ?? '').toString().isNotEmpty ? '\n🏁 ${d.data()['doctorSummary']}' : ''}',
                  ),
                  trailing: caseStatusChip((d.data()['status'] ?? CaseStatus.newCase).toString()),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: viewer, staffAccount: staffAccount, fromHistory: true)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ================================================================ ڕاپۆرتی ڕۆژانە: ژەمە دراوەکان و پێوانەکان، ڕۆژ بە ڕۆژ
DateTime? _toDate(dynamic t) => t is Timestamp ? t.toDate() : null;
String _dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Map<String, String> get vitalShortLabels => {
      'bp': tr('فشار'),
      'sugar': tr('شەکر'),
      'pulse': tr('لێدانی دڵ'),
      'spo2': tr('ئۆکسجین'),
      'resp': tr('هەناسە'),
      'temp': tr('گەرمی'),
    };

class DailyReportSection extends StatelessWidget {
  final String caseId;
  const DailyReportSection({super.key, required this.caseId});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.dosesOf(caseId).snapshots(),
      builder: (context, doseSnap) => LiveQuery(
        create: () => FirebaseService.visitsOf(caseId).snapshots(),
        builder: (context, visitSnap) {
          if (doseSnap.hasError || visitSnap.hasError) return Text(tr('هەڵە: {0}', [doseSnap.error ?? visitSnap.error]));
          if (!doseSnap.hasData || !visitSnap.hasData) return const LinearProgressIndicator(color: _teal);
          // هەر ڕۆژێک: لیستی ڕووداوەکان (کات، جۆر، دەق)
          final days = <String, List<(DateTime, bool, String)>>{};
          for (final d in doseSnap.data!.docs) {
            final at = _toDate(d.data()['givenAt']);
            if (at == null) continue;
            days.putIfAbsent(_dayKey(at), () => []).add((at, false,
                '💉 ${d.data()['name'] ?? ''} ${d.data()['dose'] ?? ''} — ${d.data()['staffName'] ?? ''}'));
          }
          for (final v in visitSnap.data!.docs) {
            final vit = v.data()['vitals'];
            if (vit is! Map) continue;
            final parts = [
              for (final e in vitalShortLabels.entries)
                if ((vit[e.key] ?? '').toString().isNotEmpty) '${CareService.isAbnormal(e.key, vit[e.key]) ? '🔴' : ''}${e.value}: ${vit[e.key]}',
            ];
            if (parts.isEmpty) continue;
            final at = _toDate(v.data()['closedAt']) ?? _toDate(v.data()['respondedAt']) ?? _toDate(v.data()['dispatchedAt']);
            if (at == null) continue;
            final danger = vit.entries.any((e) => CareService.isAbnormal(e.key.toString(), e.value));
            days.putIfAbsent(_dayKey(at), () => []).add((at, danger, '${danger ? '🚨' : '🩺'} ${parts.join(' · ')} — ${v.data()['staffName'] ?? ''}'));
          }
          if (days.isEmpty) return Padding(padding: const EdgeInsets.all(8), child: Text(tr('هێشتا هیچ شتێک تۆمار نەکراوە.'), style: const TextStyle(color: Colors.grey)));
          final keys = days.keys.toList()..sort((a, b) => b.compareTo(a));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final k in keys) ...[
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  color: const Color(0xFFE6FFFA),
                  child: Text('📅 $k', style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
                ),
                for (final e in (days[k]!..sort((a, b) => a.$1.compareTo(b.$1))))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    child: Text('${_hhmm(e.$1)}  ${e.$3}', style: TextStyle(color: e.$2 ? Colors.red : Colors.black87, fontWeight: e.$2 ? FontWeight.bold : null)),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ================================================================ ئاگادارکردنەوەی مەترسی (کارتی سوور)
class CareAlertsCard extends StatelessWidget {
  final String caseId;
  const CareAlertsCard({super.key, required this.caseId});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.alertsOf(caseId).snapshots(),
      builder: (context, snap) {
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
          ..sort((a, b) => (_toDate(b.data()['at']) ?? DateTime(2000)).compareTo(_toDate(a.data()['at']) ?? DateTime(2000)));
        if (docs.isEmpty) return const SizedBox.shrink();
        return Card(
          color: Colors.red.shade50,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.red)),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('🚨 ئاگادارکردنەوەی مەترسی'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16)),
                for (final d in docs.take(5))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      Expanded(child: Text('${AppStore.formatTimestamp(d.data()['at'])} — ${d.data()['text'] ?? ''} (${d.data()['byName'] ?? ''})')),
                      ManagerDeleteButton(ref: d.reference, what: 'ئاگادارکردنەوەی مەترسی', label: (d.data()['text'] ?? '').toString()),
                    ]),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ================================================================ پرسیاری پەرستار ← وەڵامی دکتۆر
class CareQuestionsSection extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool canAsk; // ستافی سەردان یان بەڕێوەبەر
  final bool isDoctor;
  final String myName;
  const CareQuestionsSection({super.key, required this.caseId, required this.c, this.canAsk = false, this.isDoctor = false, this.myName = ''});

  void _ask(BuildContext context) {
    final text = TextEditingController();
    final photos = <Uint8List>[];
    bool saving = false;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('پرسیار لە دکتۆر')),
          content: SingleChildScrollView(child: NoteWithPhotos(controller: text, photos: photos, label: tr('پرسیارەکەت بنووسە'))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: saving
                  ? null
                  : () async {
                      if (text.text.trim().isEmpty && photos.isEmpty) return;
                      setD(() => saving = true);
                      try {
                        await CareService.askQuestion(caseId: caseId, c: c, text: text.text.trim(), photos: photos, byName: myName);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        setD(() => saving = false);
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e]))));
                      }
                    },
              child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _answer(BuildContext context, String id, Map<String, dynamic> q) {
    final text = TextEditingController(text: (q['answer'] ?? '').toString());
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('وەڵامدانەوە')),
        content: TextField(controller: text, maxLines: 4, decoration: InputDecoration(labelText: tr('وەڵامەکەت'), border: const OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: () async {
              if (text.text.trim().isEmpty) return;
              await CareService.answerQuestion(
                  caseId: caseId, questionId: id, q: q, answer: text.text.trim(), byName: myName, patientName: (c['patientName'] ?? '').toString());
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasDoctor = (c['careDoctorAccessUid'] ?? '').toString().isNotEmpty;
    return LiveQuery(
      create: () => CareService.questionsOf(caseId).snapshots(),
      builder: (context, snap) {
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
          ..sort((a, b) => (_toDate(b.data()['at']) ?? DateTime(3000)).compareTo(_toDate(a.data()['at']) ?? DateTime(3000)));
        if (docs.isEmpty && !(canAsk && hasDoctor)) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (canAsk && hasDoctor)
              OutlinedButton.icon(
                onPressed: () => _ask(context),
                icon: const Icon(Icons.help_outline, color: _teal),
                label: Text(tr('پرسیار لە د. {0}', [c['careDoctorName'] ?? ''])),
              ),
            for (final d in docs)
              Card(
                color: (d.data()['answer'] ?? '').toString().isEmpty ? const Color(0xFFFFF8E1) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('❓ ${d.data()['byName'] ?? ''} · ${AppStore.formatTimestamp(d.data()['at'])}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      if ((d.data()['text'] ?? '').toString().isNotEmpty) Text('${d.data()['text']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      if ((d.data()['photos'] as List?)?.isNotEmpty ?? false)
                        Wrap(spacing: 6, children: [
                          for (final p in (d.data()['photos'] as List).whereType<Blob>())
                            InkWell(
                              onTap: () => showImageFull(context, p.bytes),
                              child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(p.bytes, width: 70, height: 70, fit: BoxFit.cover)),
                            ),
                        ]),
                      const Divider(),
                      if ((d.data()['answer'] ?? '').toString().isEmpty)
                        isDoctor
                            ? Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: _teal),
                                  onPressed: () => _answer(context, d.id, d.data()),
                                  icon: const Icon(Icons.reply, color: Colors.white),
                                  label: Text(tr('وەڵامدانەوە'), style: const TextStyle(color: Colors.white)),
                                ),
                              )
                            : Text(tr('⏳ چاوەڕێی وەڵامی دکتۆر'), style: const TextStyle(color: Colors.orange))
                      else
                        Text('🩺 ${tr('د. {0}', [d.data()['answerBy'] ?? ''])} · ${AppStore.formatTimestamp(d.data()['answeredAt'])}\n${d.data()['answer']}'),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ================================================================ ڕەچەتەی فەرمی دکتۆر
class PrescriptionsSection extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool isManager;
  final bool isDoctor;
  final String myName;
  const PrescriptionsSection({super.key, required this.caseId, required this.c, this.isManager = false, this.isDoctor = false, this.myName = ''});

  void _write(BuildContext context) {
    final rows = <List<TextEditingController>>[
      [TextEditingController(), TextEditingController(), TextEditingController(), TextEditingController()],
    ];
    final note = TextEditingController();
    bool saving = false;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('نووسینی ڕەچەتە')),
          content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < rows.length; i++)
                  Card(
                    color: const Color(0xFFF7FAFC),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Column(children: [
                        Row(children: [
                          Expanded(child: TextField(controller: rows[i][0], decoration: InputDecoration(labelText: tr('ناوی دەرمان'), isDense: true))),
                          if (rows.length > 1) IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () => setD(() => rows.removeAt(i))),
                        ]),
                        TextField(controller: rows[i][1], decoration: InputDecoration(labelText: tr('بڕ (نموونە 500mg)'), isDense: true)),
                        Row(children: [
                          Expanded(child: TextField(controller: rows[i][2], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('چەند جار لە ڕۆژێکدا'), isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: rows[i][3], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('بۆ چەند ڕۆژ؟'), isDense: true))),
                        ]),
                      ]),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => setD(() => rows.add([TextEditingController(), TextEditingController(), TextEditingController(), TextEditingController()])),
                  icon: const Icon(Icons.add),
                  label: Text(tr('دەرمانێکی تر')),
                ),
                TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: tr('ئامۆژگاری / تێبینی'), border: const OutlineInputBorder())),
              ],
            ),
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: saving
                  ? null
                  : () async {
                      final items = [
                        for (final r in rows)
                          if (r[0].text.trim().isNotEmpty)
                            {
                              'name': r[0].text.trim(),
                              'dose': r[1].text.trim(),
                              'perDay': AppStore.normalizeDigits(r[2].text.trim()),
                              'days': AppStore.normalizeDigits(r[3].text.trim()),
                            },
                      ];
                      if (items.isEmpty) return;
                      setD(() => saving = true);
                      try {
                        await CareService.proposePrescription(caseId: caseId, c: c, items: items, note: note.text.trim(), byName: myName);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        setD(() => saving = false);
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e]))));
                      }
                    },
              child: Text(tr('ناردن بۆ بەڕێوەبەر'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => CareService.prescriptionsOf(caseId).snapshots(),
      builder: (context, snap) {
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
          ..sort((a, b) => (_toDate(b.data()['createdAt']) ?? DateTime(3000)).compareTo(_toDate(a.data()['createdAt']) ?? DateTime(3000)));
        if (docs.isEmpty && !isDoctor) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isDoctor)
              OutlinedButton.icon(onPressed: () => _write(context), icon: const Icon(Icons.edit_document, color: _teal), label: Text(tr('نووسینی ڕەچەتە'))),
            for (final d in docs)
              Card(
                color: d.data()['status'] == 'pending' ? const Color(0xFFFFF8E1) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStore.formatTimestamp(d.data()['createdAt']), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      Text(CareService.prescriptionText(d.data())),
                      const SizedBox(height: 4),
                      if (d.data()['status'] == 'pending' && isManager)
                        Wrap(spacing: 8, children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                            onPressed: () => CareService.decidePrescription(caseId, d.id, d.data(), c, true),
                            child: Text(tr('ڕەزامەندی و ناردن بۆ نەخۆش'), style: const TextStyle(color: Colors.white)),
                          ),
                          OutlinedButton(
                            onPressed: () => CareService.decidePrescription(caseId, d.id, d.data(), c, false),
                            child: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: Colors.red)),
                          ),
                        ])
                      else
                        Text(
                          d.data()['status'] == 'approved'
                              ? tr('✓ پەسەند کرا و نێردرا بۆ نەخۆش')
                              : d.data()['status'] == 'rejected'
                                  ? tr('✗ ڕەتکرایەوە')
                                  : tr('چاوەڕێی ڕەزامەندی بەڕێوەبەر'),
                          style: TextStyle(color: d.data()['status'] == 'approved' ? Colors.green : (d.data()['status'] == 'rejected' ? Colors.red : Colors.orange)),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ================================================================ پوختەی کۆتایی دکتۆر
class DoctorSummarySection extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool isDoctor;
  final bool isManager;
  final String myName;
  const DoctorSummarySection({super.key, required this.caseId, required this.c, this.isDoctor = false, this.isManager = false, this.myName = ''});

  void _write(BuildContext context) {
    final text = TextEditingController(text: (c['doctorSummaryDraft'] ?? c['doctorSummary'] ?? '').toString());
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('پوختەی کۆتایی (ئارەزوومەندانە)')),
        content: TextField(
          controller: text,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: tr('نەخۆش چۆن بوو، چی بۆ کرا، ئامۆژگاری دوای ئەوە'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: () async {
              if (text.text.trim().isEmpty) return;
              await CareService.saveDoctorSummary(caseId, c, text.text.trim(), myName);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(tr('ناردن بۆ بەڕێوەبەر'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final has = (c['doctorSummary'] ?? '').toString().isNotEmpty;
    final draft = (c['doctorSummaryDraft'] ?? '').toString();
    final showDraft = draft.isNotEmpty && (isManager || isDoctor);
    if (!has && !showDraft && !isDoctor) return const SizedBox.shrink();
    return Card(
      color: showDraft ? const Color(0xFFFFF8E1) : const Color(0xFFF0FFF4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('🏁 پوختەی کۆتایی دکتۆر'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
            if (has) ...[
              Text('${tr('د. {0}', [c['doctorSummaryBy'] ?? ''])} · ${AppStore.formatTimestamp(c['doctorSummaryAt'])}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              Text('${c['doctorSummary']}'),
            ],
            if (showDraft) ...[
              const Divider(),
              Text(tr('چاوەڕێی ڕەزامەندی بەڕێوەبەر'), style: const TextStyle(color: Colors.orange, fontSize: 12)),
              Text(draft),
              if (isManager)
                Wrap(spacing: 8, children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () => CareService.decideDoctorSummary(caseId, c, true),
                    child: Text(tr('ڕەزامەندی'), style: const TextStyle(color: Colors.white)),
                  ),
                  OutlinedButton(
                    onPressed: () => CareService.decideDoctorSummary(caseId, c, false),
                    child: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: Colors.red)),
                  ),
                ]),
            ],
            if (!has && !showDraft) Text(tr('ئارەزوومەندانەیە؛ ئەگەر ویستت لە کۆتایی چارەسەردا بینووسە.'), style: const TextStyle(color: Colors.grey)),
            if (isDoctor)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(onPressed: () => _write(context), icon: const Icon(Icons.edit), label: Text(has || showDraft ? tr('گۆڕین') : tr('نووسین'))),
              ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ شاشەی ڕێکخراوی نەخۆش بۆ دکتۆر
class DoctorPatientScreen extends StatefulWidget {
  final String caseId;
  final UserAccount account;
  const DoctorPatientScreen({super.key, required this.caseId, required this.account});

  @override
  State<DoctorPatientScreen> createState() => _DoctorPatientScreenState();
}

class _DoctorPatientScreenState extends State<DoctorPatientScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream = FirebaseService.cases.doc(widget.caseId).snapshots();
  String get caseId => widget.caseId;
  UserAccount get account => widget.account;

  Widget _section(IconData icon, String title, Widget child, {bool open = false, Color? color}) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ExpansionTile(
          initiallyExpanded: open,
          leading: Icon(icon, color: color ?? _teal),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
          children: [child],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('فایلی نەخۆش')), centerTitle: true),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          final c = snap.data?.data();
          if (c == null) return const Center(child: CircularProgressIndicator(color: _teal));
          final diseases = ((c['chronicDiseases'] as List?) ?? const []).join('، ');
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Card(
                color: const Color(0xFFE6FFFA),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c['patientName'] ?? ''}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _teal)),
                      const SizedBox(height: 4),
                      Text(tr('تەمەن: {0} · ڕەگەز: {1} · گرووپی خوێن: {2}', [c['age'] ?? '-', c['gender'] ?? '-', c['bloodGroup'] ?? '-'])),
                      if (diseases.isNotEmpty) Text(tr('نەخۆشی درێژخایەن: {0}', [diseases])),
                      Text('${c['service'] ?? ''}', style: const TextStyle(color: Colors.grey)),
                      if (c['doctorUntil'] is Timestamp)
                        Text(tr('داخرا؛ تا {0} دەیبینیت', [AppStore.formatTimestamp(c['doctorUntil'])]), style: const TextStyle(color: Colors.orange)),
                    ],
                  ),
                ),
              ),
              AllergyBanner(c['allergies']),
              CareAlertsCard(caseId: caseId),
              _section(Icons.today, tr('📊 ڕاپۆرتی ڕۆژانە'), DailyReportSection(caseId: caseId), open: true),
              _section(Icons.forum, tr('💬 پرسیارەکانی پەرستار'), CareQuestionsSection(caseId: caseId, c: c, isDoctor: true, myName: account.name)),
              _section(Icons.medication, tr('💊 چارەسەر و دەرمان'), CareTreatmentSection(caseId: caseId, c: c, isDoctor: true, myName: account.name)),
              _section(Icons.edit_document, tr('📝 ڕەچەتە'), PrescriptionsSection(caseId: caseId, c: c, isDoctor: true, myName: account.name)),
              _section(Icons.science, tr('🧪 داواکاری فەحس'), CareLabRequestsSection(caseId: caseId, c: c, isDoctor: true, myName: account.name)),
              PatientHistorySection(
                  patientUid: (c['patientUid'] ?? '').toString(),
                  currentCaseId: caseId,
                  viewer: CaseViewer.doctor,
                  staffAccount: account,
                  subjectKey: (c['subjectKey'] ?? 'self').toString()),
              DoctorSummarySection(caseId: caseId, c: c, isDoctor: true, myName: account.name),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: caseId, viewer: CaseViewer.doctor, staffAccount: account)),
                ),
                icon: const Icon(Icons.folder_open, color: _teal),
                label: Text(tr('📂 هەموو وردەکارییەکانی فایل')),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ================================================================ ڕادەستکردن: کار و تێبینی پەرستارانی پێشوو لە هەمان فایل
// پەرستاری دواتر لە شاشەی سەرداندا دەیبینێت چی کراوە و چی نووسراوە.
class PreviousNurseWork extends StatelessWidget {
  final String caseId;
  final String currentVisitId;
  const PreviousNurseWork({super.key, required this.caseId, required this.currentVisitId});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: () => FirebaseService.visitsOf(caseId).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
            .where((d) => d.id != currentVisitId && d.data()['stage'] == 'closed' && d.data()['status'] != 'cancelled')
            .toList()
          ..sort((a, b) => (_toDate(b.data()['closedAt']) ?? DateTime(2000)).compareTo(_toDate(a.data()['closedAt']) ?? DateTime(2000)));
        if (docs.isEmpty) return const SizedBox.shrink();
        return Card(
          color: const Color(0xFFF7FAFC),
          child: ExpansionTile(
            initiallyExpanded: true,
            leading: const Icon(Icons.assignment_return, color: _teal),
            title: Text(tr('📋 کار و تێبینی پەرستارانی پێشوو'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(tr('{0} سەردانی پێشوو لەم فایلەدا', [docs.length]), style: const TextStyle(fontSize: 12)),
            childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            children: [
              for (final d in docs.take(5)) _visit(d.data()),
              if (docs.length > 5) Text(tr('بۆ سەردانە کۆنترەکان فایلەکە بکەرەوە.'), style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        );
      },
    );
  }

  Widget _visit(Map<String, dynamic> v) {
    final procs = asMapList(v['procedures']);
    final meds = asMapList(v['medications']);
    final notes = v['sectionNotes'] is Map
        ? (v['sectionNotes'] as Map).values.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final vit = v['vitals'] is Map ? Map<String, dynamic>.from(v['vitals'] as Map) : null;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('👩‍⚕️ ${v['staffName'] ?? ''} · ${AppStore.formatTimestamp(v['closedAt'])}', style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
          if (vit != null && vit.values.any((e) => e.toString().isNotEmpty)) VitalsText(vit),
          for (final p in procs)
            Text('• ${Catalog.nameOf(Catalog.procedures, (p['id'] ?? '').toString())}${(p['note'] ?? '').toString().isNotEmpty ? ' — ${p['note']}' : ''}'),
          if (meds.isNotEmpty) Text('💊 ${medicationsText(meds)}'),
          for (final n in notes) Text('📝 $n'),
          if ((v['note'] ?? '').toString().isNotEmpty) Text('📝 ${v['note']}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
