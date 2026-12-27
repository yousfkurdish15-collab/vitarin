// visit_work_screen.dart
// فایلی کاری ستاف لە کاتی سەردان (بەپێی بەڵگەنامەی پڕۆژە، بەشی ١٣):
//   پێوانە بنەڕەتییەکانی جەستە: BP, Sugar, Pulse, SpO₂, Respiration, Temperature
//   کردارەکان (لە لیستی گۆڕاو) + تێبینی بۆ هەر یەکێک
//   دەرمان (ناو، ژەم، کات)
//   پشکنینەکانی تاقیگە (بۆ داواکاری تاقیگە)
//   تێبینی و وێنەی کار
//   حسابات: نرخی هەر خاڵێک (خزمەتگوزاری، کردار، تاقیگە، زیادە) ← کۆی گشتی ← وەرگرتن و واسڵ.
//   حسابات لە cases/{id}/billing/{visitId} هەڵدەگیرێت و نەخۆش نایبینێت.
//   هەر بەشێک تێبینی خۆی هەیە (sectionNotes).
//   ئەگەر ١٥ خولەک دوای قۆناغی پارەدان دانەخرا، بە خۆکار دادەخرێت.
//   داخستن + بەدواداچوون. یاسای ١٥ خولەک: ئەگەر دوای قۆناغی پارەدان زیاتر لە ١٥ خولەک
//   داخستن دواکەوت، ستاف دەبێت هۆکارەکەی بنووسێت.

import 'dart:async';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'firebase_service.dart';
import 'tr.dart';

Color _teal = Color(0xFF2C7A7B);

class VisitWorkScreen extends StatefulWidget {
  final String caseId;
  final String visitId;
  final Map<String, dynamic> caseData;
  final UserAccount? staff;

  VisitWorkScreen({super.key, required this.caseId, required this.visitId, required this.caseData, this.staff});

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
  static Map<String, String> get _vitalLabels => {
    'bp': tr('فشاری خوێن (Blood Pressure) — نموونە 120/80'),
    'sugar': tr('شەکری خوێن (Blood Sugar) mg/dL'),
    'pulse': tr('لێدانی دڵ (Pulse) /min'),
    'spo2': tr('ئۆکسجین (Oxygen Saturation) %'),
    'resp': tr('هەناسەدان (Respiration) /min'),
    'temp': tr('پلەی گەرمی (Temperature) °C'),
  };

  // کردارەکان: id ← تێبینی
  final Map<String, TextEditingController> _procedures = {};
  final List<Map<String, TextEditingController>> _meds = [];
  final _noteController = TextEditingController();
  final List<Uint8List> _photos = [];
  final Set<String> _labTests = {};

  // حسابات: هەر خاڵێک ناو + بڕی پارە
  final List<_BillLine> _bill = [];
  final _receivedController = TextEditingController();
  final _paymentNoteController = TextEditingController();
  String _receiptNo = '';
  Timestamp? _receiptAt;
  Map<String, num> _servicePrices = {};
  Map<String, num> _labPrices = {};
  Timer? _deadlineTimer;
  bool _autoClosing = false;

  // تێبینی کۆتایی هەر بەشێک
  static Map<String, String> get _sectionNoteLabels => {
    'vitals': tr('تێبینی پێوانەکان'),
    'procedures': tr('تێبینی کردارەکان'),
    'meds': tr('تێبینی دەرمان'),
    'lab': tr('تێبینی تاقیگە'),
    'photos': tr('تێبینی وێنەکان'),
  };
  final Map<String, TextEditingController> _sectionNotes = {
    for (final k in _sectionNoteLabels.keys) k: TextEditingController(),
  };

  bool get _isLabCase => widget.caseData['type'] == 'lab';
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _labTestsStream = FirebaseService.streamLabTests();

  num get _billTotal => _bill.fold<num>(0, (s, l) => s + _num(l.amount.text));

  Map<String, dynamic> _billingMap() => {
        'items': [
          for (final l in _bill)
            if (l.name.text.trim().isNotEmpty || _num(l.amount.text) > 0)
              {'name': l.name.text.trim(), 'amount': _num(l.amount.text), 'source': l.source, 'refId': l.refId},
        ],
        'received': _num(_receivedController.text),
        'note': _paymentNoteController.text.trim(),
        'receiptNo': _receiptNo,
        if (_receiptAt != null) 'receiptAt': _receiptAt,
        'patientName': widget.caseData['patientName'] ?? '',
      };

  void _addLine(String name, num price, {String source = 'custom', String refId = ''}) {
    if (refId.isNotEmpty && _bill.any((l) => l.source == source && l.refId == refId)) return;
    _bill.add(_BillLine(name: name, amount: price > 0 ? price.toStringAsFixed(0) : '', source: source, refId: refId));
  }

  void _removeLine(String source, String refId) {
    final i = _bill.indexWhere((l) => l.source == source && l.refId == refId);
    if (i >= 0) _bill.removeAt(i).dispose();
  }

  // ئەگەر حسابات هێشتا دروست نەکرابوو: تەنها کردارەکانی پەرستار (و فەحسی تاقیگە) بە نرخی بنەڕەتی.
  // خزمەتگوزارییەکانی داواکاری نرخیان نییە؛ تەنها داواکارین.
  void _seedBill() {
    final names = (widget.caseData['services'] as List?) ?? const [];
    if (_isLabCase) {
      final testIds = (widget.caseData['labTestIds'] as List?) ?? const [];
      for (var i = 0; i < names.length; i++) {
        final id = i < testIds.length ? testIds[i].toString() : '';
        _addLine(names[i].toString(), _labPrices[id] ?? 0, source: 'lab', refId: id.isEmpty ? names[i].toString() : id);
      }
    }
    for (final pid in _procedures.keys) {
      _addLine(Catalog.nameOf(Catalog.procedures, pid, 'ku'), _servicePrices[pid] ?? 0, source: 'procedure', refId: pid);
    }
  }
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
      final sn = _visit['sectionNotes'];
      if (sn is Map) {
        for (final e in _sectionNotes.entries) {
          e.value.text = (sn[e.key] ?? '').toString();
        }
      }
      final prices = await Future.wait([FirebaseService.loadServicePrices(), FirebaseService.loadLabPrices()]);
      _servicePrices = prices[0];
      _labPrices = prices[1];
      final bill = await FirebaseService.loadBilling(widget.caseId, widget.visitId);
      if (bill != null) {
        for (final i in (bill['items'] as List?) ?? const []) {
          if (i is Map) {
            _bill.add(_BillLine(
              name: (i['name'] ?? '').toString(),
              amount: ((i['amount'] as num?) ?? 0) > 0 ? (i['amount'] as num).toStringAsFixed(0) : '',
              source: (i['source'] ?? 'custom').toString(),
              refId: (i['refId'] ?? '').toString(),
            ));
          }
        }
        final r = (bill['received'] as num?) ?? 0;
        _receivedController.text = r > 0 ? r.toStringAsFixed(0) : '';
        _paymentNoteController.text = (bill['note'] ?? '').toString();
        _receiptNo = (bill['receiptNo'] ?? '').toString();
        if (bill['receiptAt'] is Timestamp) _receiptAt = bill['receiptAt'] as Timestamp;
      } else {
        _seedBill();
      }
      _deadlineTimer = Timer.periodic(const Duration(seconds: 20), (_) => _checkDeadline());
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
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
    _paymentNoteController.dispose();
    _receivedController.dispose();
    for (final l in _bill) {
      l.dispose();
    }
    for (final c in _sectionNotes.values) {
      c.dispose();
    }
    _deadlineTimer?.cancel();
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
      'sectionNotes': {for (final e in _sectionNotes.entries) e.key: e.value.text.trim()},
      'photos': _photos.map((p) => Blob(p)).toList(),
      if (_isLabCase) 'labTests': _labTests.toList(),
    };
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, _collectWork(), log: true);
      await FirebaseService.saveBilling(widget.caseId, widget.visitId, _billingMap(), _visit);
      if (mounted) _snack(tr('پاشەکەوت کرا ✓'), Colors.green);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _addPhoto(ImageSource source) async {
    if (_photos.length >= 3) {
      _snack(tr('زۆرترین ٣ وێنە'), Colors.orange);
      return;
    }
    // قەبارە بچووک دەکرێتەوە، چونکە هەموو زانیاری سەردان دەبێت لە ١ مێگابایت کەمتر بێت
    final image = await ImagePicker().pickImage(source: source, imageQuality: 50, maxWidth: 1024, maxHeight: 1024);
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 250 * 1024) {
      _snack(tr('وێنەکە زۆر گەورەیە'), Colors.red);
      return;
    }
    setState(() => _photos.add(bytes));
  }

  // قۆناغی پارەدان
  Future<void> _toPayment() async {
    if (_noteController.text.trim().isEmpty) {
      _snack(tr('تکایە تێبینی سەردانەکە بنووسە'), Colors.orange);
      return;
    }
    setState(() => _saving = true);
    try {
      final work = _collectWork();
      await FirebaseService.saveBilling(widget.caseId, widget.visitId, _billingMap(), _visit);
      await FirebaseService.enterPaymentStage(widget.caseId, widget.visitId, work, patientName: (widget.caseData['patientName'] ?? '').toString());
      final d = await FirebaseService.visitsOf(widget.caseId).doc(widget.visitId).get();
      _visit = d.data() ?? _visit;
      if (mounted) _snack(tr('قۆناغی پارەدان: نرخی کۆتایی ببینە، پارە وەربگرە و واسڵ دەربکە.'), Colors.blue);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
    if (mounted) setState(() => _saving = false);
  }

  // یاسای ١٥ خولەک: داخستنی خۆکار ئەگەر کات تەواو بوو
  Future<void> _checkDeadline() async {
    final deadline = _visit['closeDeadline'];
    if (!mounted) return;
    setState(() {}); // نوێکردنەوەی کاتی ماوە
    if (_autoClosing || _stage != VisitStage.payment || deadline is! Timestamp) return;
    if (DateTime.now().isBefore(deadline.toDate())) return;
    _autoClosing = true;
    _deadlineTimer?.cancel();
    try {
      final work = _collectWork();
      await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, work);
      await FirebaseService.saveBilling(widget.caseId, widget.visitId, _billingMap(), _visit);
      await FirebaseService.autoCloseIfExpired(
        caseId: widget.caseId,
        caseData: widget.caseData,
        visitId: widget.visitId,
        visitData: {..._visit, ...work},
      );
      if (!mounted) return;
      _snack(tr('⏱ {0} خولەک تەواو بوو؛ فایلەکە بە خۆکار داخرا', [FirebaseService.closeMinutes]), Colors.orange);
      Navigator.pop(context, true);
    } catch (e) {
      _autoClosing = false;
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  // وەرگرتنی پارە ← واسڵ
  Future<void> _issueReceipt() async {
    final received = _num(_receivedController.text);
    if (_billTotal <= 0) {
      _snack(tr('تکایە نرخی خاڵەکان بنووسە'), Colors.orange);
      return;
    }
    if (received <= 0) {
      _snack(tr('تکایە بڕی پارەی وەرگیراو بنووسە'), Colors.orange);
      return;
    }
    setState(() => _saving = true);
    try {
      if (_receiptNo.isEmpty) _receiptNo = FirebaseService.newReceiptNo();
      _receiptAt = Timestamp.now();
      _visit['closeDeadline'] = await FirebaseService.issueReceipt(widget.caseId, widget.visitId, _billingMap(), _visit);
      if (mounted) {
        _snack(tr('واسڵ تۆمار کرا ✓ تکایە لە ماوەی {0} خولەکدا فایلەکە دابخە', [FirebaseService.closeMinutes]), Colors.green);
        _showReceipt();
      }
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
    if (mounted) setState(() => _saving = false);
  }

  void _showReceipt() {
    final total = _billTotal;
    final received = _num(_receivedController.text);
    final remaining = total - received;
    String money(num v) => tr('{0} د.ع', [v.toStringAsFixed(0)]);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(children: [Icon(Icons.receipt_long, color: _teal), SizedBox(width: 6), Text(tr('واسڵی پارەدان'))]),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('ڤیتارین — کۆمەڵگەی چاودێری و تەندروستی'), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: _teal)),
                const Divider(),
                Text(tr('ژمارەی واسڵ: {0}', [_receiptNo])),
                Text(tr('بەروار: {0}', [AppStore.formatTimestamp(_receiptAt)])),
                Text(tr('نەخۆش: {0}', [widget.caseData['patientName'] ?? ''])),
                Text(tr('ستاف: {0}', [_visit['staffName'] ?? widget.staff?.name ?? ''])),
                const Divider(),
                for (final l in _bill)
                  if (l.name.text.trim().isNotEmpty || _num(l.amount.text) > 0)
                    Row(children: [Expanded(child: Text(l.name.text.trim())), Text(money(_num(l.amount.text)))]),
                const Divider(),
                Row(children: [Expanded(child: Text(tr('کۆی گشتی'), style: TextStyle(fontWeight: FontWeight.bold))), Text(money(total), style: const TextStyle(fontWeight: FontWeight.bold))]),
                Row(children: [Expanded(child: Text(tr('وەرگیراو'))), Text(money(received), style: const TextStyle(color: Colors.green))]),
                if (remaining != 0)
                  Row(children: [Expanded(child: Text(remaining > 0 ? tr('ماوە (قەرز)') : tr('زیادە'))), Text(money(remaining.abs()), style: const TextStyle(color: Colors.red))]),
                if (_paymentNoteController.text.trim().isNotEmpty) ...[const Divider(), Text(tr('تێبینی: {0}', [_paymentNoteController.text.trim()]))],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('داخستن'))),
        ],
      ),
    );
  }

  Widget _sectionNote(String key) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: TextField(
          controller: _sectionNotes[key],
          maxLines: 2,
          decoration: InputDecoration(
            labelText: _sectionNoteLabels[key],
            prefixIcon: Icon(Icons.edit_note, color: _teal),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
      );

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
                  setDialogState(() => error = tr('ژمارەی ڕۆژ دەبێت لە نێوان ١ و ٣٦٥ بێت'));
                  return;
                }
              }
              final doctor = doctorController.text.trim();
              if (selectedItem?.needsDoctor == true && doctor.isEmpty) {
                setDialogState(() => error = tr('تکایە ناوی دکتۆری پسپۆڕ بنووسە'));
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
              setDialogState(() => error = tr('تکایە ڕوونی بکەرەوە بۆچی لە ماوەی {0} خولەکدا دانەخرا', [FirebaseService.closeMinutes]));
              return;
            }
            setDialogState(() {
              saving = true;
              error = null;
            });
            try {
              // دوایین گۆڕانکارییەکان (لەوانە پارەدان) پاشەکەوت دەکرێن پێش داخستن
              final work = _collectWork();
              final bill = _billingMap();
              await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, work);
              await FirebaseService.saveBilling(widget.caseId, widget.visitId, bill, _visit);
              _deadlineTimer?.cancel();
              final visitData = {..._visit, ...work};
              await FirebaseService.closeVisit(
                caseId: widget.caseId,
                visitId: widget.visitId,
                caseData: widget.caseData,
                visitData: visitData,
                billing: bill,
                note: _noteController.text.trim(),
                followUp: fu,
                lateReason: isLate ? lateController.text.trim() : '',
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(content: Text(tr('سەردانەکە داخرا ✓ فایلەکە لای تۆ دادەخرێت')), backgroundColor: Colors.green),
                );
                Navigator.pop(this.context, true);
              }
            } catch (e) {
              setDialogState(() {
                saving = false;
                error = tr('هەڵە: {0}', [e]);
              });
            }
          }

          return AlertDialog(
            title: Text(tr('داخستنی سەردانی ژمارە {0}', [dayNumber])),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isLate) ...[
                      Text(tr('⚠️ زیاتر لە {0} خولەک تێپەڕی. ئەم سەردانە وەک «داخستنی دواکەوتوو» تۆمار دەکرێت.', [FirebaseService.closeMinutes]),
                          style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: lateController,
                        maxLines: 2,
                        decoration: InputDecoration(labelText: tr('هۆکاری دواکەوتن (پێویستە)'), border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(tr('ئایا نەخۆش پێویستی بە بەدواداچوون هەیە؟'), style: TextStyle(fontWeight: FontWeight.bold)),
                    RadioListTile<String>(
                      value: '',
                      groupValue: selectedType,
                      activeColor: _teal,
                      contentPadding: EdgeInsets.zero,
                      title: Text(tr('نەخێر - فایلەکە دابخە')),
                      onChanged: (v) => setDialogState(() => selectedType = v ?? ''),
                    ),
                    for (final t in types)
                      RadioListTile<String>(
                        value: t.id,
                        groupValue: selectedType,
                        activeColor: _teal,
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.name()),
                        onChanged: (v) => setDialogState(() => selectedType = v ?? ''),
                      ),
                    if (selectedItem?.needsDays == true)
                      TextField(
                        controller: daysController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: tr('بۆ چەند ڕۆژی تر؟'), border: OutlineInputBorder()),
                      ),
                    if (selectedItem?.needsDoctor == true) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: doctorController,
                        decoration: InputDecoration(labelText: tr('ناوی دکتۆری پسپۆڕ'), border: OutlineInputBorder()),
                      ),
                    ],
                    if (selectedType.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: fuNoteController,
                        decoration: InputDecoration(labelText: tr('ڕێنمایی بەدواداچوون (ئارەزوومەندانە)'), border: OutlineInputBorder()),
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
              TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _teal),
                onPressed: saving ? null : save,
                child: saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(tr('داخستن'), style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _title(String text, IconData icon) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Row(children: [Icon(icon, color: _teal), const SizedBox(width: 6), Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _teal))]),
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
          IconButton(icon: const Icon(Icons.save), tooltip: tr('پاشەکەوتکردن'), onPressed: _saving || _loading ? null : _save),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: _teal))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text('${widget.caseData['service']}', style: const TextStyle(fontWeight: FontWeight.bold)),

                _title(tr('پێوانە بنەڕەتییەکانی جەستە'), Icons.monitor_heart),
                for (final e in _vitals.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: e.value,
                      keyboardType: TextInputType.text,
                      decoration: InputDecoration(labelText: _vitalLabels[e.key], border: const OutlineInputBorder(), isDense: true),
                    ),
                  ),

                _sectionNote('vitals'),

                _title(tr('کردارەکان'), Icons.healing),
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
                              title: Text(p.name()),
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _procedures[p.id] = TextEditingController();
                                  _addLine(p.nameKu, _servicePrices[p.id] ?? 0, source: 'procedure', refId: p.id);
                                } else {
                                  _procedures.remove(p.id)?.dispose();
                                  _removeLine('procedure', p.id);
                                }
                              }),
                            ),
                            if (_procedures.containsKey(p.id))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TextField(
                                  controller: _procedures[p.id],
                                  decoration: InputDecoration(labelText: tr('تێبینی: {0}', [p.name()]), border: const OutlineInputBorder(), isDense: true),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),

                _sectionNote('procedures'),

                _title(tr('دەرمان'), Icons.medication),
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
                                  decoration: InputDecoration(labelText: tr('ناوی دەرمان'), isDense: true),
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
                              Expanded(child: TextField(controller: _meds[i]['dose'], decoration: InputDecoration(labelText: tr('ژەم (Dose)'), isDense: true))),
                              const SizedBox(width: 8),
                              Expanded(child: TextField(controller: _meds[i]['schedule'], decoration: InputDecoration(labelText: tr('کات / ماوە'), isDense: true))),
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
                  icon: Icon(Icons.add, color: _teal),
                  label: Text(tr('زیادکردنی دەرمان'), style: TextStyle(color: _teal)),
                ),
                _sectionNote('meds'),

                if (_isLabCase) ...[
                  _title(tr('پشکنینەکانی تاقیگە (خوێن وەرگیرا بۆ)'), Icons.science),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _labTestsStream,
                    builder: (context, snap) {
                      final names = snap.hasData
                          ? snap.data!.docs.where((d) => d.data()['archived'] != true).map((d) => (d.data()['name'] ?? '').toString()).where((n) => n.isNotEmpty).toList()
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
                  _sectionNote('lab'),
                ],

                _title(tr('تێبینی سەردان'), Icons.notes),
                TextField(
                  controller: _noteController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(labelText: tr('چی کرا، دۆخی نەخۆش'), border: OutlineInputBorder(), alignLabelWithHint: true),
                ),

                _title(tr('وێنەی کار (ئارەزوومەندانە)'), Icons.photo_camera),
                Text(tr('⚠️ تەنها وێنەی پێویست. پاراستنی نهێنی نەخۆش ڕەچاو بکە.'), style: TextStyle(fontSize: 12, color: Colors.grey)),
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
                    IconButton(icon: Icon(Icons.camera_alt, color: _teal), onPressed: () => _addPhoto(ImageSource.camera)),
                    IconButton(icon: Icon(Icons.photo_library, color: _teal), onPressed: () => _addPhoto(ImageSource.gallery)),
                  ],
                ),
                _sectionNote('photos'),

                _title(tr('حسابات (تەنها ستاف و بەڕێوەبەر دەیبینن)'), Icons.payments),
                Text(tr('نرخی هەر کارێک بنووسە. کۆی گشتی خۆکار کۆ دەکرێتەوە.'), style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 6),
                for (var i = 0; i < _bill.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _bill[i].name,
                            readOnly: _bill[i].source != 'custom',
                            decoration: InputDecoration(labelText: tr('خاڵ'), border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _bill[i].amount,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(labelText: tr('دینار'), border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => setState(() => _bill.removeAt(i).dispose()),
                        ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => setState(() => _addLine('', 0)),
                  icon: Icon(Icons.add, color: _teal),
                  label: Text(tr('زیادکردنی خاڵی تر (کەرەستە، گواستنەوە...)'), style: TextStyle(color: _teal)),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _teal.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    children: [
                      Expanded(child: Text(tr('کۆی گشتی'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                      Text(tr('{0} دینار', [_billTotal.toStringAsFixed(0)]), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _teal)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _receivedController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: tr('پارەی وەرگیراو (دینار)'),
                    helperText: _billTotal - _num(_receivedController.text) > 0 && _num(_receivedController.text) > 0
                        ? tr('ماوە: {0} دینار', [(_billTotal - _num(_receivedController.text)).toStringAsFixed(0)])
                        : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _paymentNoteController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: tr('تێبینی حسابات'),
                    prefixIcon: Icon(Icons.edit_note, color: _teal),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (inPayment) ...[
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size(double.infinity, 48)),
                    onPressed: _saving ? null : _issueReceipt,
                    icon: const Icon(Icons.receipt_long, color: Colors.white),
                    label: Text(_receiptNo.isEmpty ? tr('پارە وەرگیرا ← دەرکردنی واسڵ') : tr('نوێکردنەوەی واسڵ ({0})', [_receiptNo]),
                        style: const TextStyle(color: Colors.white, fontSize: 15)),
                  ),
                  if (_receiptNo.isNotEmpty)
                    TextButton.icon(
                      onPressed: _showReceipt,
                      icon: Icon(Icons.visibility, color: _teal),
                      label: Text(tr('پیشاندانی واسڵ'), style: TextStyle(color: _teal)),
                    ),
                ],
                const SizedBox(height: 18),

                if (!inPayment)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, minimumSize: const Size(double.infinity, 50)),
                    onPressed: _saving ? null : _toPayment,
                    icon: const Icon(Icons.payments, color: Colors.white),
                    label: Text(tr('تەواوبوونی کار ← قۆناغی پارەدان'), style: TextStyle(color: Colors.white, fontSize: 15)),
                  )
                else ...[
                  if (minutesLeft != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        minutesLeft > 0
                            ? tr('⏱ {0} خولەک ماوە بۆ داخستنی فایل (دوای واسڵ)', [minutesLeft])
                            : tr('⚠️ کاتی {0} خولەک تەواو بوو؛ فایلەکە بە خۆکار دادەخرێت.', [FirebaseService.closeMinutes]),
                        style: TextStyle(color: minutesLeft > 0 ? Colors.orange : Colors.red, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 50)),
                    onPressed: _saving ? null : _closeDialog,
                    icon: const Icon(Icons.lock, color: Colors.white),
                    label: Text(tr('داخستنی فایل'), style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ],
                const SizedBox(height: 30),
              ],
            ),
    );
  }
}

// خاڵێکی حسابات
class _BillLine {
  final TextEditingController name;
  final TextEditingController amount;
  final String source; // service | procedure | lab | custom
  final String refId;
  _BillLine({required String name, required String amount, required this.source, this.refId = ''})
      : name = TextEditingController(text: name),
        amount = TextEditingController(text: amount);
  void dispose() {
    name.dispose();
    amount.dispose();
  }
}
