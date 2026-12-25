// visit_work_screen.dart
// فایلی کاری ستاف لە کاتی سەردان (بەپێی بەڵگەنامەی پڕۆژە، بەشی ١٣):
//   پێوانە بنەڕەتییەکانی جەستە: BP, Sugar, Pulse, SpO₂, Respiration, Temperature
//   کردارەکان (لە لیستی گۆڕاو) + تێبینی بۆ هەر یەکێک
//   دەرمان (ناو، ژەم، کات)
//   پشکنینەکانی تاقیگە (بۆ داواکاری تاقیگە)
//   تێبینی و وێنەی کار
//   قۆناغی پارەدان: کۆی گشتی، بڕی وەرگیراو، تێبینی
//   داخستن + بەدواداچوون. یاسای ١٥ خولەک: ئەگەر دوای قۆناغی پارەدان زیاتر لە ١٥ خولەک
//   داخستن دواکەوت، ستاف دەبێت هۆکارەکەی بنووسێت.

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'firebase_service.dart';

const Color _teal = Color(0xFF2C7A7B);

class VisitWorkScreen extends StatefulWidget {
  final String caseId;
  final String visitId;
  final Map<String, dynamic> caseData;
  final UserAccount? staff;

  const VisitWorkScreen({super.key, required this.caseId, required this.visitId, required this.caseData, this.staff});

  @override
  State<VisitWorkScreen> createState() => _VisitWorkScreenState();
}

class _VisitWorkScreenState extends State<VisitWorkScreen> {
  bool _loading = true;
  bool _saving = false;
  Map<String, dynamic> _visit = {};

  // پێوانەکان
  final Map<String, TextEditingController> _vitals = {
    'bp': TextEditingController(),
    'sugar': TextEditingController(),
    'pulse': TextEditingController(),
    'spo2': TextEditingController(),
    'resp': TextEditingController(),
    'temp': TextEditingController(),
  };
  static const Map<String, String> _vitalLabels = {
    'bp': 'فشاری خوێن (Blood Pressure) — نموونە 120/80',
    'sugar': 'شەکری خوێن (Blood Sugar) mg/dL',
    'pulse': 'لێدانی دڵ (Pulse) /min',
    'spo2': 'ئۆکسجین (Oxygen Saturation) %',
    'resp': 'هەناسەدان (Respiration) /min',
    'temp': 'پلەی گەرمی (Temperature) °C',
  };

  // کردارەکان: id ← تێبینی
  final Map<String, TextEditingController> _procedures = {};
  final List<Map<String, TextEditingController>> _meds = [];
  final _noteController = TextEditingController();
  final List<Uint8List> _photos = [];
  final Set<String> _labTests = {};

  // پارەدان
  final _totalController = TextEditingController();
  final _receivedController = TextEditingController();
  final _paymentNoteController = TextEditingController();

  bool get _isLabCase => widget.caseData['type'] == 'lab';
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _labTestsStream = FirebaseService.streamLabTests();

  Map<String, dynamic> _paymentMap() => {
        'total': _num(_totalController.text),
        'received': _num(_receivedController.text),
        'note': _paymentNoteController.text.trim(),
      };
  String get _stage => (_visit['stage'] ?? VisitStage.working).toString();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await FirebaseService.visitsOf(widget.caseId).doc(widget.visitId).get();
      _visit = d.data() ?? {};
      final v = _visit['vitals'];
      if (v is Map) {
        for (final e in _vitals.entries) {
          e.value.text = (v[e.key] ?? '').toString();
        }
      }
      for (final p in (_visit['procedures'] as List?) ?? const []) {
        if (p is Map) _procedures[(p['id'] ?? '').toString()] = TextEditingController(text: (p['note'] ?? '').toString());
      }
      for (final m in (_visit['medications'] as List?) ?? const []) {
        if (m is Map) {
          _meds.add({
            'name': TextEditingController(text: (m['name'] ?? '').toString()),
            'dose': TextEditingController(text: (m['dose'] ?? '').toString()),
            'schedule': TextEditingController(text: (m['schedule'] ?? '').toString()),
          });
        }
      }
      _noteController.text = (_visit['note'] ?? '').toString();
      for (final p in (_visit['photos'] as List?) ?? const []) {
        if (p is Blob) _photos.add(p.bytes);
      }
      final tests = (_visit['labTests'] as List?) ?? (widget.caseData['labTests'] as List?) ?? const [];
      _labTests.addAll(tests.map((e) => e.toString()));
      final pay = _visit['payment'];
      if (pay is Map) {
        _totalController.text = (pay['total'] ?? '').toString();
        _receivedController.text = (pay['received'] ?? '').toString();
        _paymentNoteController.text = (pay['note'] ?? '').toString();
      }
    } catch (e) {
      if (mounted) _snack('هەڵە: $e', Colors.red);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final c in _vitals.values) {
      c.dispose();
    }
    for (final c in _procedures.values) {
      c.dispose();
    }
    for (final m in _meds) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    _noteController.dispose();
    _totalController.dispose();
    _receivedController.dispose();
    _paymentNoteController.dispose();
    super.dispose();
  }

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  num _num(String s) => num.tryParse(AppStore.normalizeDigits(s)) ?? 0;

  Map<String, dynamic> _collectWork() {
    final roleName = Catalog.nameOf(Catalog.staffRoles, widget.staff?.staffRole ?? '', 'ku');
    return {
      'vitals': {for (final e in _vitals.entries) e.key: AppStore.normalizeDigits(e.value.text.trim())},
      'procedures': [
        for (final e in _procedures.entries) {'id': e.key, 'note': e.value.text.trim()},
      ],
      'medications': [
        for (final m in _meds)
          if (m['name']!.text.trim().isNotEmpty)
            {
              'name': m['name']!.text.trim(),
              'dose': m['dose']!.text.trim(),
              'schedule': m['schedule']!.text.trim(),
              'by': '${widget.staff?.name ?? ''} - $roleName',
            },
      ],
      'note': _noteController.text.trim(),
      'photos': _photos.map((p) => Blob(p)).toList(),
      if (_isLabCase) 'labTests': _labTests.toList(),
    };
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, _collectWork());
      if (mounted) _snack('پاشەکەوت کرا ✓', Colors.green);
    } catch (e) {
      if (mounted) _snack('هەڵە: $e', Colors.red);
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _addPhoto(ImageSource source) async {
    if (_photos.length >= 3) {
      _snack('زۆرترین ٣ وێنە', Colors.orange);
      return;
    }
    // قەبارە بچووک دەکرێتەوە، چونکە هەموو زانیاری سەردان دەبێت لە ١ مێگابایت کەمتر بێت
    final image = await ImagePicker().pickImage(source: source, imageQuality: 50, maxWidth: 1024, maxHeight: 1024);
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 250 * 1024) {
      _snack('وێنەکە زۆر گەورەیە', Colors.red);
      return;
    }
    setState(() => _photos.add(bytes));
  }

  // قۆناغی پارەدان
  Future<void> _toPayment() async {
    if (_noteController.text.trim().isEmpty) {
      _snack('تکایە تێبینی سەردانەکە بنووسە', Colors.orange);
      return;
    }
    setState(() => _saving = true);
    try {
      final work = _collectWork()..['payment'] = _paymentMap();
      await FirebaseService.enterPaymentStage(widget.caseId, widget.visitId, work);
      final d = await FirebaseService.visitsOf(widget.caseId).doc(widget.visitId).get();
      _visit = d.data() ?? _visit;
      if (mounted) _snack('قۆناغی پارەدان. تکایە لە ماوەی ${FirebaseService.closeMinutes} خولەکدا فایلەکە دابخە.', Colors.blue);
    } catch (e) {
      if (mounted) _snack('هەڵە: $e', Colors.red);
    }
    if (mounted) setState(() => _saving = false);
  }

  // داخستن + بەدواداچوون
  void _closeDialog() {
    final dayNumber = (_visit['dayNumber'] as num?)?.toInt() ?? 1;
    final current = widget.caseData['followUp'] is Map ? Map<String, dynamic>.from(widget.caseData['followUp'] as Map) : null;
    String selectedType = (current?['typeId'] ?? '').toString();
    final daysController = TextEditingController(text: ((current?['days'] as num?)?.toInt() ?? 0) > 0 ? current!['days'].toString() : '');
    final doctorController = TextEditingController(text: (current?['doctor'] ?? '').toString());
    final fuNoteController = TextEditingController(text: (current?['note'] ?? '').toString());
    final lateController = TextEditingController();
    final deadline = _visit['closeDeadline'];
    final isLate = deadline is Timestamp && DateTime.now().isAfter(deadline.toDate());
    bool saving = false;
    String? error;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final types = Catalog.active(Catalog.followUps);
          final currentItem = Catalog.find(Catalog.followUps, selectedType);
          if (currentItem != null && !types.any((t) => t.id == currentItem.id)) types.add(currentItem);
          final selectedItem = Catalog.find(Catalog.followUps, selectedType);

          Future<void> save() async {
            Map<String, dynamic>? fu;
            if (selectedType.isNotEmpty) {
              int days = 0;
              if (selectedItem?.needsDays == true) {
                days = int.tryParse(AppStore.normalizeDigits(daysController.text)) ?? 0;
                if (days < 1 || days > 365) {
                  setDialogState(() => error = 'ژمارەی ڕۆژ دەبێت لە نێوان ١ و ٣٦٥ بێت');
                  return;
                }
              }
              final doctor = doctorController.text.trim();
              if (selectedItem?.needsDoctor == true && doctor.isEmpty) {
                setDialogState(() => error = 'تکایە ناوی دکتۆری پسپۆڕ بنووسە');
                return;
              }
              final samePlan = current != null && current['typeId'] == selectedType && ((current['days'] as num?)?.toInt() ?? 0) == days;
              fu = {
                'typeId': selectedType,
                'nameKu': selectedItem?.nameKu ?? selectedType,
                'days': days,
                'doctor': doctor,
                'note': fuNoteController.text.trim(),
                'fromVisit': samePlan ? ((current['fromVisit'] as num?)?.toInt() ?? dayNumber) : dayNumber,
              };
            }
            // یاسای ١٥ خولەک: ڕوونکردنەوە پێویستە
            if (isLate && lateController.text.trim().isEmpty) {
              setDialogState(() => error = 'تکایە ڕوونی بکەرەوە بۆچی لە ماوەی ${FirebaseService.closeMinutes} خولەکدا دانەخرا');
              return;
            }
            setDialogState(() {
              saving = true;
              error = null;
            });
            try {
              // دوایین گۆڕانکارییەکان (لەوانە پارەدان) پاشەکەوت دەکرێن پێش داخستن
              final work = _collectWork()..['payment'] = _paymentMap();
              await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, work);
              final visitData = {..._visit, ...work};
              await FirebaseService.closeVisit(
                caseId: widget.caseId,
                visitId: widget.visitId,
                caseData: widget.caseData,
                visitData: visitData,
                note: _noteController.text.trim(),
                followUp: fu,
                lateReason: isLate ? lateController.text.trim() : '',
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('سەردانەکە داخرا ✓ فایلەکە لای تۆ دادەخرێت'), backgroundColor: Colors.green),
                );
                Navigator.pop(this.context, true);
              }
            } catch (e) {
              setDialogState(() {
                saving = false;
                error = 'هەڵە: $e';
              });
            }
          }

          return AlertDialog(
            title: Text('داخستنی سەردانی ژمارە $dayNumber'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isLate) ...[
                      Text('⚠️ زیاتر لە ${FirebaseService.closeMinutes} خولەک تێپەڕی. ئەم سەردانە وەک «داخستنی دواکەوتوو» تۆمار دەکرێت.',
                          style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: lateController,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'هۆکاری دواکەوتن (پێویستە)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const Text('ئایا نەخۆش پێویستی بە بەدواداچوون هەیە؟', style: TextStyle(fontWeight: FontWeight.bold)),
                    RadioListTile<String>(
                      value: '',
                      groupValue: selectedType,
                      activeColor: _teal,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('نەخێر - فایلەکە دابخە'),
                      onChanged: (v) => setDialogState(() => selectedType = v ?? ''),
                    ),
                    for (final t in types)
                      RadioListTile<String>(
                        value: t.id,
                        groupValue: selectedType,
                        activeColor: _teal,
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.nameKu),
                        onChanged: (v) => setDialogState(() => selectedType = v ?? ''),
                      ),
                    if (selectedItem?.needsDays == true)
                      TextField(
                        controller: daysController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'بۆ چەند ڕۆژی تر؟', border: OutlineInputBorder()),
                      ),
                    if (selectedItem?.needsDoctor == true) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: doctorController,
                        decoration: const InputDecoration(labelText: 'ناوی دکتۆری پسپۆڕ', border: OutlineInputBorder()),
                      ),
                    ],
                    if (selectedType.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: fuNoteController,
                        decoration: const InputDecoration(labelText: 'ڕێنمایی بەدواداچوون (ئارەزوومەندانە)', border: OutlineInputBorder()),
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error!, style: const TextStyle(color: Colors.red)),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('پاشگەزبوونەوە')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _teal),
                onPressed: saving ? null : save,
                child: saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('داخستن', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _title(String text, IconData icon) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Row(children: [Icon(icon, color: _teal), const SizedBox(width: 6), Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _teal))]),
      );

  @override
  Widget build(BuildContext context) {
    final inPayment = _stage == VisitStage.payment;
    final deadline = _visit['closeDeadline'];
    final minutesLeft = deadline is Timestamp ? deadline.toDate().difference(DateTime.now()).inMinutes : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _teal,
        title: Text('${widget.caseData['patientName']}'),
        actions: [
          IconButton(icon: const Icon(Icons.save), tooltip: 'پاشەکەوتکردن', onPressed: _saving || _loading ? null : _save),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _teal))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text('${widget.caseData['service']}', style: const TextStyle(fontWeight: FontWeight.bold)),

                _title('پێوانە بنەڕەتییەکانی جەستە', Icons.monitor_heart),
                for (final e in _vitals.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: e.value,
                      keyboardType: TextInputType.text,
                      decoration: InputDecoration(labelText: _vitalLabels[e.key], border: const OutlineInputBorder(), isDense: true),
                    ),
                  ),

                _title('کردارەکان', Icons.healing),
                ValueListenableBuilder<int>(
                  valueListenable: Catalog.version,
                  builder: (context, _, __) => Column(
                    children: [
                      for (final p in Catalog.active(Catalog.procedures))
                        Column(
                          children: [
                            CheckboxListTile(
                              value: _procedures.containsKey(p.id),
                              activeColor: _teal,
                              contentPadding: EdgeInsets.zero,
                              title: Text(p.nameKu),
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _procedures[p.id] = TextEditingController();
                                } else {
                                  _procedures.remove(p.id)?.dispose();
                                }
                              }),
                            ),
                            if (_procedures.containsKey(p.id))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TextField(
                                  controller: _procedures[p.id],
                                  decoration: InputDecoration(labelText: 'تێبینی: ${p.nameKu}', border: const OutlineInputBorder(), isDense: true),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),

                _title('دەرمان', Icons.medication),
                for (var i = 0; i < _meds.length; i++)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _meds[i]['name'],
                                  decoration: const InputDecoration(labelText: 'ناوی دەرمان', isDense: true),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => setState(() {
                                  for (final c in _meds.removeAt(i).values) {
                                    c.dispose();
                                  }
                                }),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(child: TextField(controller: _meds[i]['dose'], decoration: const InputDecoration(labelText: 'ژەم (Dose)', isDense: true))),
                              const SizedBox(width: 8),
                              Expanded(child: TextField(controller: _meds[i]['schedule'], decoration: const InputDecoration(labelText: 'کات / ماوە', isDense: true))),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => setState(() => _meds.add({
                        'name': TextEditingController(),
                        'dose': TextEditingController(),
                        'schedule': TextEditingController(),
                      })),
                  icon: const Icon(Icons.add, color: _teal),
                  label: const Text('زیادکردنی دەرمان', style: TextStyle(color: _teal)),
                ),

                if (_isLabCase) ...[
                  _title('پشکنینەکانی تاقیگە (خوێن وەرگیرا بۆ)', Icons.science),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _labTestsStream,
                    builder: (context, snap) {
                      final names = snap.hasData
                          ? snap.data!.docs.map((d) => (d.data()['name'] ?? '').toString()).where((n) => n.isNotEmpty).toList()
                          : _labTests.toList();
                      for (final t in _labTests) {
                        if (!names.contains(t)) names.add(t);
                      }
                      return Column(
                        children: [
                          for (final n in names)
                            CheckboxListTile(
                              value: _labTests.contains(n),
                              activeColor: _teal,
                              contentPadding: EdgeInsets.zero,
                              title: Text(n),
                              onChanged: (v) => setState(() => v == true ? _labTests.add(n) : _labTests.remove(n)),
                            ),
                        ],
                      );
                    },
                  ),
                ],

                _title('تێبینی سەردان', Icons.notes),
                TextField(
                  controller: _noteController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'چی کرا، دۆخی نەخۆش', border: OutlineInputBorder(), alignLabelWithHint: true),
                ),

                _title('وێنەی کار (ئارەزوومەندانە)', Icons.photo_camera),
                const Text('⚠️ تەنها وێنەی پێویست. پاراستنی نهێنی نەخۆش ڕەچاو بکە.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < _photos.length; i++)
                      Stack(
                        children: [
                          ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(_photos[i], width: 80, height: 80, fit: BoxFit.cover)),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: () => setState(() => _photos.removeAt(i)),
                              child: const CircleAvatar(radius: 11, backgroundColor: Colors.red, child: Icon(Icons.close, size: 14, color: Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    IconButton(icon: const Icon(Icons.camera_alt, color: _teal), onPressed: () => _addPhoto(ImageSource.camera)),
                    IconButton(icon: const Icon(Icons.photo_library, color: _teal), onPressed: () => _addPhoto(ImageSource.gallery)),
                  ],
                ),

                _title('پارەدان', Icons.payments),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _totalController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'کۆی گشتی (دینار)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _receivedController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'وەرگیراو (دینار)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _paymentNoteController,
                  decoration: const InputDecoration(labelText: 'تێبینی پارەدان', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 18),

                if (!inPayment)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, minimumSize: const Size(double.infinity, 50)),
                    onPressed: _saving ? null : _toPayment,
                    icon: const Icon(Icons.payments, color: Colors.white),
                    label: const Text('تەواوبوونی کار ← قۆناغی پارەدان', style: TextStyle(color: Colors.white, fontSize: 15)),
                  )
                else ...[
                  if (minutesLeft != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        minutesLeft > 0
                            ? '⏱ $minutesLeft خولەک ماوە بۆ داخستنی فایل'
                            : '⚠️ کاتی ${FirebaseService.closeMinutes} خولەک تەواو بوو. لە کاتی داخستندا هۆکار بنووسە.',
                        style: TextStyle(color: minutesLeft > 0 ? Colors.orange : Colors.red, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 50)),
                    onPressed: _saving ? null : _closeDialog,
                    icon: const Icon(Icons.lock, color: Colors.white),
                    label: const Text('داخستنی فایل', style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ],
                const SizedBox(height: 30),
              ],
            ),
    );
  }
}
