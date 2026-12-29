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
import 'care_service.dart';
import 'care_screens.dart';
import 'patient_extras.dart';
import 'resident_service.dart';
import 'resident_screens.dart';
import 'accounts_service.dart';
import 'lab_screens.dart';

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
  // دکتۆری خولاوە: مێژووی نەخۆش (History)، پشکنین، دەستنیشانکردن، پلان
  bool get _isResident => widget.staff?.staffRole == ResidentService.role;
  final Map<String, TextEditingController> _doctorNotes = {
    'history': TextEditingController(),
    'exam': TextEditingController(),
    'diagnosis': TextEditingController(),
    'plan': TextEditingController(),
  };
  static Map<String, String> get _doctorLabels => {
        'history': tr('مێژووی نەخۆش (History)'),
        'exam': tr('پشکنین'),
        'diagnosis': tr('دەستنیشانکردن'),
        'plan': tr('پلان'),
      };

  final Map<String, TextEditingController> _sectionNotes = {
    for (final k in _sectionNoteLabels.keys) k: TextEditingController(),
  };

  bool get _isLabCase => widget.caseData['type'] == 'lab';
  bool get _isRecollect => _visit['recollect'] == true; // دووبارە وەرگرتنی نموونە: بێ پارە
  num _sampleFee = 0; // نرخی سەحب (بەڕێوەبەر دیاری دەکات)
  // کرێی ڕێگا: لە شوێنی پەرستار (کاتی قبوڵکردن) تا شوێنی نەخۆش
  Map<String, dynamic> _travelCfg = const {};
  double? _travelKm;
  num _travelExtra = 0;
  String _travelExtraText = '';
  bool get _travelManual => _travelKm == null;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _labTestsStream = FirebaseService.streamLabTests();

  num get _billTotal => _bill.fold<num>(0, (s, l) => s + _num(l.amount.text));

  Map<String, dynamic> _billingMap() => {
        'items': [
          for (final l in _bill)
            if (l.name.text.trim().isNotEmpty || _num(l.amount.text) > 0)
              {'name': l.name.text.trim(), 'amount': _num(l.amount.text), 'source': l.source, 'refId': l.refId},
        ],
        // بڕیاری خاوەن پڕۆژە: قەرز نییە، هەمووی کاش وەردەگیرێت
        'received': _billTotal,
        'method': 'cash',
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
      // پارەی سەحب بۆ پەرستار (پارەی فەحس بۆ تاقیگەیە)
      if (names.isNotEmpty) _addLine('وەرگرتنی نموونە (سەحب)', _sampleFee, source: 'sample', refId: 'sample');
    }
    for (final pid in _procedures.keys) {
      _addLine(Catalog.nameOf(Catalog.procedures, pid, 'ku'), _servicePrices[pid] ?? 0, source: 'procedure', refId: pid);
    }
    // کرێی ڕێگا: یەک جار بۆ هەر سەردانێک
    if (_travelKm != null) {
      _addLine(_travelName(), _travelPrice(_travelKm!), source: 'travel', refId: 'travel');
    } else {
      _addLine('کرێی ڕێگا (دووری دیاری نەکرا)', 0, source: 'travel', refId: 'travel');
    }
  }

  List<Map<String, dynamic>> get _tiers =>
      ((_travelCfg['tiers'] as List?) ?? AccountsService.defaultTravelTiers).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  num _travelPrice(double km) => AccountsService.tierPrice(_tiers, km) + _travelExtra;

  String _travelName() => 'کرێی ڕێگا (${_travelKm!.toStringAsFixed(1)} کم$_travelExtraText)';

  void _computeTravel() {
    final v = _visit;
    final t = v['readyAt'] ?? v['appointmentAt'] ?? v['respondedAt'];
    final when = t is Timestamp ? t.toDate() : DateTime.now();
    _travelExtra = 0;
    final parts = <String>[];
    if (AccountsService.isNight(when)) {
      _travelExtra += (_travelCfg['night'] as num?) ?? AccountsService.defaultNightExtra;
      parts.add('شەو');
    }
    if (v['emergency'] == true) {
      _travelExtra += (_travelCfg['emergency'] as num?) ?? AccountsService.defaultEmergencyExtra;
      parts.add('فریاکەوتن');
    }
    _travelExtraText = parts.isEmpty ? '' : ' + ${parts.join(' + ')}';
    final to = AccountsService.parseLatLng((widget.caseData['location'] ?? '').toString());
    final lat = v['startLat'], lng = v['startLng'];
    _travelKm = (to != null && lat is num && lng is num)
        ? AccountsService.distanceKm(lat.toDouble(), lng.toDouble(), to.$1, to.$2)
        : null;
  }

  // ئەگەر GPS نەبوو: پەرستار پلەی دووری هەڵدەبژێرێت (بەڕێوەبەر لە واسڵدا «دەستی» دەبینێت)
  Widget _manualTravelPicker() {
    final i = _bill.indexWhere((l) => l.source == 'travel');
    if (i < 0 || !_travelManual) return const SizedBox.shrink();
    double prev = 0;
    final items = <DropdownMenuItem<int>>[];
    for (var k = 0; k < _tiers.length; k++) {
      final km = ((_tiers[k]['km'] as num?) ?? 0).toDouble();
      items.add(DropdownMenuItem(
        value: k,
        child: Text(tr('{0} تا {1} کم', [prev.toStringAsFixed(0), km.toStringAsFixed(0)])),
      ));
      prev = km;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('📍 شوێن (GPS) نەبوو، دووری ڕێگا دیاری بکە:'), style: const TextStyle(fontWeight: FontWeight.bold)),
        DropdownButton<int>(
          isExpanded: true,
          hint: Text(tr('دووری')),
          value: _manualTier,
          items: items,
          onChanged: (k) => setState(() {
            _manualTier = k;
            if (k == null) return;
            final km = ((_tiers[k]['km'] as num?) ?? 0).toDouble();
            _bill[i].name.text = 'کرێی ڕێگا (دەستی: تا ${km.toStringAsFixed(0)} کم$_travelExtraText)';
            _bill[i].amount.text = (AccountsService.tierPrice(_tiers, km) + _travelExtra).toStringAsFixed(0);
          }),
        ),
      ]),
    );
  }

  int? _manualTier;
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
        _alertedSig = _vitalSig();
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
      final dn = _visit['doctorNotes'];
      if (dn is Map) {
        for (final e in _doctorNotes.entries) {
          e.value.text = (dn[e.key] ?? '').toString();
        }
      }
      final sn = _visit['sectionNotes'];
      if (sn is Map) {
        for (final e in _sectionNotes.entries) {
          e.value.text = (sn[e.key] ?? '').toString();
        }
      }
      final prices = await Future.wait([FirebaseService.loadServicePrices(), FirebaseService.loadLabPrices()]);
      _servicePrices = prices[0];
      _labPrices = prices[1];
      try {
        final cfg = (await AccountsService.settings.get()).data();
        _sampleFee = (cfg?['sampleFee'] as num?) ?? 0;
      } catch (_) {}
      try {
        _travelCfg = await AccountsService.travelConfig();
      } catch (_) {
        _travelCfg = {'tiers': AccountsService.defaultTravelTiers, 'night': AccountsService.defaultNightExtra, 'emergency': AccountsService.defaultEmergencyExtra};
      }
      _computeTravel();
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
    for (final c in _doctorNotes.values) {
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
      if (_isResident) 'doctorNotes': {for (final e in _doctorNotes.entries) e.key: e.value.text.trim()},
      'photos': _photos.map((p) => Blob(p)).toList(),
      if (_isLabCase) 'labTests': _labTests.toList(),
    };
  }

  // ئاگادارکردنەوەی مەترسی: ئەگەر پێوانەیەک لە سنوور دەرچێت (یەکجار بۆ هەمان ژمارەکان)
  String _alertedSig = '';
  String _vitalSig() => _vitals.entries.map((e) => '${e.key}=${e.value.text.trim()}').join('|');

  Future<void> _checkDanger() async {
    final vit = {for (final e in _vitals.entries) e.key: e.value.text.trim()};
    final dangers = CareService.vitalDangers(vit);
    final sig = _vitalSig();
    if (dangers.isEmpty || sig == _alertedSig) return;
    _alertedSig = sig;
    try {
      await CareService.raiseAlert(
        caseId: widget.caseId,
        c: widget.caseData,
        visitId: widget.visitId,
        dangers: dangers,
        staffName: widget.staff?.name ?? '',
        staffPhone: widget.staff?.phone ?? '',
        vitals: vit,
      );
      if (mounted) {
        final hasDoctor = (widget.caseData['careDoctorAccessUid'] ?? '').toString().isNotEmpty;
        _snack(hasDoctor ? tr('🚨 پێوانەی مەترسیدار — بەڕێوەبەر و دکتۆر ئاگادار کرانەوە') : tr('🚨 پێوانەی مەترسیدار — بەڕێوەبەر و دکتۆری خەفەر ئاگادار کرانەوە'), Colors.red);
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, _collectWork(), log: true);
      await _checkDanger();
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
    if (_travelManual && _bill.any((l) => l.source == 'travel' && _num(l.amount.text) <= 0)) {
      _snack(tr('تکایە دووری ڕێگا دیاری بکە'), Colors.orange);
      return;
    }
    if (received != _billTotal) _receivedController.text = _billTotal.toStringAsFixed(0);
    setState(() => _saving = true);
    try {
      if (_receiptNo.isEmpty) _receiptNo = FirebaseService.newReceiptNo();
      _receiptAt = Timestamp.now();
      _visit['closeDeadline'] = await FirebaseService.issueReceipt(widget.caseId, widget.visitId, _billingMap(), _visit);
      if (mounted) {
        _snack(tr('واسڵ تۆمار کرا ✓ تکایە لە ماوەی {0} خولەکدا فایلەکە دابخە', [FirebaseService.closeMinutes]), Colors.green);
        await _showReceipt();
        // دوای واسڵ پانێڵی داخستن / هێشتنەوەی فایل بە خۆکار دەکرێتەوە
        if (mounted) _closeDialog();
      }
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _showReceipt() {
    final total = _billTotal;
    final received = total; // هەمیشە تەواو
    final remaining = total - received;
    String money(num v) => tr('{0} د.ع', [v.toStringAsFixed(0)]);
    return showDialog(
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

  // داخستن: دوای واسڵ پانێڵێک دەکرێتەوە — داخستنی فایل یان هێشتنەوەی بە چالاکی.
  // ئەگەر فایلەکە چالاکە و ڕۆژی کۆتایی نییە، پرسیار ناکرێت و تەنها سەردانەکە دادەخرێت.
  Future<void> _closeDialog() async {
    final c = widget.caseData;
    final active = c['activeCare'] == true;
    if (active && !CareService.isLastVisitOfPlan(c)) {
      await _finishVisit(keepActive: true);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(active ? tr('دوایین سەردانی پلانەکەیە') : tr('کاری ئەم سەردانە تەواو بوو')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size(double.infinity, 52)),
              onPressed: () => Navigator.pop(dialogContext, 'close'),
              icon: const Icon(Icons.task_alt, color: Colors.white),
              label: Text(tr('١. داخستنی فایلی نەخۆش'), style: const TextStyle(color: Colors.white, fontSize: 15)),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 52)),
              onPressed: () => Navigator.pop(dialogContext, 'keep'),
              icon: const Icon(Icons.monitor_heart, color: Colors.white),
              label: Text(active ? tr('٢. درێژکردنەوەی فایلی چالاک') : tr('٢. هێشتنەوەی فایلی نەخۆش (چالاک)'), style: const TextStyle(color: Colors.white, fontSize: 15)),
            ),
            if (active && (c['careDoctorAccessUid'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr('ئەگەر دابخرێت، دکتۆری پسپۆڕ {0} کاتژمێری تر فایلەکە دەبینێت، پاشان دەچێتە ئەرشیف.', [CareService.doctorHoursAfterClose]),
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە')))],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'close') {
      await _finishVisit(closeFile: true);
      return;
    }
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => CarePlanScreen(caseData: c, staffName: (_visit['staffName'] ?? widget.staff?.name ?? '').toString())),
    );
    if (result == null || !mounted) return;
    await _finishVisit(plan: Map<String, dynamic>.from(result['plan'] as Map), photos: List<Map<String, dynamic>>.from(result['photos'] as List));
  }

  Future<void> _finishVisit({bool keepActive = false, bool closeFile = false, Map<String, dynamic>? plan, List<Map<String, dynamic>> photos = const []}) async {
    final dayNumber = (_visit['dayNumber'] as num?)?.toInt() ?? 1;
    final deadline = _visit['closeDeadline'];
    final isLate = deadline is Timestamp && DateTime.now().isAfter(deadline.toDate());
    String lateReason = '';
    if (isLate) {
      final reason = await _askLateReason();
      if (reason == null || !mounted) return;
      lateReason = reason;
    }
    Map<String, dynamic>? fu;
    if (keepActive) {
      fu = widget.caseData['followUp'] is Map ? Map<String, dynamic>.from(widget.caseData['followUp'] as Map) : {'typeId': 'fu_daily_treatment', 'nameKu': 'چارەسەری ڕۆژانە', 'days': 0, 'fromVisit': dayNumber};
    } else if (plan != null) {
      final onlyDoctor = plan['useTreatment'] != true;
      final typeId = onlyDoctor ? 'fu_specialist' : (plan['kind'] == 'cannula' ? 'fu_iv_cannula' : 'fu_daily_treatment');
      fu = {
        'typeId': typeId,
        'nameKu': Catalog.find(Catalog.followUps, typeId)?.nameKu ?? '',
        'days': (plan['days'] as num?)?.toInt() ?? 0,
        'doctor': (plan['doctorName'] ?? '').toString(),
        'note': (plan['generalNote'] ?? '').toString(),
        'fromVisit': dayNumber,
      };
    }
    setState(() => _saving = true);
    try {
      final work = _collectWork();
      final bill = _billingMap();
      await FirebaseService.saveVisitWork(widget.caseId, widget.visitId, work);
      await FirebaseService.saveBilling(widget.caseId, widget.visitId, bill, _visit);
      _deadlineTimer?.cancel();
      // وێنەکانی تێبینی پێش داخستن (دوای داخستن فایلەکە لای ستاف دادەخرێت)
      if (photos.isNotEmpty) await CareService.addPhotos(widget.caseId, photos, byName: (_visit['staffName'] ?? '').toString());
      await FirebaseService.closeVisit(
        caseId: widget.caseId,
        visitId: widget.visitId,
        caseData: widget.caseData,
        visitData: {..._visit, ...work},
        billing: bill,
        note: _noteController.text.trim(),
        followUp: fu,
        lateReason: lateReason,
        carePlan: plan,
        closeActiveFile: closeFile,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(plan != null
            ? tr('سەردانەکە داخرا ✓ داواکاری چالاکی فایل نێردرا بۆ بەڕێوەبەر')
            : (keepActive ? tr('سەردانەکە داخرا ✓ فایلەکە چالاک دەمێنێتەوە') : tr('سەردانەکە داخرا ✓ فایلەکە لای تۆ دادەخرێت'))),
        backgroundColor: Colors.green,
      ));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(tr('هەڵە: {0}', [e]), Colors.red);
      }
    }
  }

  // دووبارە وەرگرتنی نموونە: هیچ پارە و واسڵێک نییە
  Widget _recollectView() => Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(backgroundColor: _teal, title: Text('${widget.caseData['patientName']}')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Card(
            color: Colors.orange.shade50,
            child: ListTile(
              leading: const Icon(Icons.replay, color: Colors.orange),
              title: Text(tr('دووبارە وەرگرتنی نموونە — بێ پارە و بێ واسڵ')),
            ),
          ),
          AllergyBanner(widget.caseData['allergies']),
          OpenMapButton((widget.caseData['location'] ?? '').toString()),
          LabSampleCard(
            caseId: widget.caseId,
            c: widget.caseData,
            staffName: (_visit['staffName'] ?? widget.staff?.name ?? '').toString(),
            recollectVisit: true,
            onRecollected: _finishRecollect,
          ),
        ]),
      );

  Future<void> _finishRecollect() async {
    await FirebaseService.closeVisit(
      caseId: widget.caseId,
      visitId: widget.visitId,
      caseData: widget.caseData,
      visitData: _visit,
      billing: {'items': const [], 'received': 0, 'method': 'none', 'note': 'دووبارە وەرگرتنی نموونە', 'receiptNo': ''},
      note: tr('دووبارە وەرگرتنی نموونە'),
    );
    if (mounted) Navigator.pop(context, true);
  }

  Future<String?> _askLateReason() {
    final c = TextEditingController();
    String? error;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('⚠️ زیاتر لە {0} خولەک تێپەڕی. ئەم سەردانە وەک «داخستنی دواکەوتوو» تۆمار دەکرێت.', [FirebaseService.closeMinutes])),
          content: TextField(
            controller: c,
            maxLines: 2,
            decoration: InputDecoration(labelText: tr('هۆکاری دواکەوتن (پێویستە)'), errorText: error, border: const OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: () {
                if (c.text.trim().isEmpty) {
                  setD(() => error = tr('تکایە ڕوونی بکەرەوە بۆچی لە ماوەی {0} خولەکدا دانەخرا', [FirebaseService.closeMinutes]));
                  return;
                }
                Navigator.pop(dialogContext, c.text.trim());
              },
              child: Text(tr('داخستن'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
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
    if (!_loading && _isRecollect) return _recollectView();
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
                AllergyBanner(widget.caseData['allergies']),
                PreviousNurseWork(caseId: widget.caseId, currentVisitId: widget.visitId),
                OpenMapButton((widget.caseData['location'] ?? '').toString()),
                // فایلی چالاک: پلان و چارەسەرەکان؛ هەر ژەمێک کە دەدرێت بە کات تۆمار دەکرێت
                if ((widget.caseData['careDoctorAccessUid'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  CareQuestionsSection(caseId: widget.caseId, c: widget.caseData, canAsk: true, myName: widget.staff?.name ?? ''),
                ],
                if (widget.caseData['activeCare'] == true) ...[
                  const SizedBox(height: 8),
                  if (widget.caseData['carePlan'] is Map)
                    Card(
                      color: const Color(0xFFE6FFFA),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(planSummary(Map<String, dynamic>.from(widget.caseData['carePlan'] as Map))),
                      ),
                    ),
                  CareTreatmentSection(
                    caseId: widget.caseId,
                    c: widget.caseData,
                    myName: (_visit['staffName'] ?? widget.staff?.name ?? '').toString(),
                    visitId: widget.visitId,
                  ),
                ],

                // پەرستار: ئەگەر دکتۆری پسپۆڕ نەبوو ← دکتۆری خەفەر
                if (!_isResident && (widget.caseData['careDoctorAccessUid'] ?? '').toString().isEmpty)
                  ResidentHelpCard(caseId: widget.caseId, c: widget.caseData, staff: widget.staff),
                // دکتۆری خولاوە: بەشی دکتۆر
                if (_isResident) ...[
                  _title(tr('🩺 بەشی دکتۆر'), Icons.medical_services),
                  for (final e in _doctorNotes.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: e.value,
                        maxLines: e.key == 'exam' || e.key == 'history' ? 4 : 2,
                        decoration: InputDecoration(labelText: _doctorLabels[e.key], border: const OutlineInputBorder(), filled: true, fillColor: Colors.white),
                      ),
                    ),
                  ResidentToolsCard(caseId: widget.caseId, visitId: widget.visitId, c: widget.caseData, visit: _visit, staff: widget.staff),
                ],
                if (_isLabCase)
                  LabSampleCard(caseId: widget.caseId, c: widget.caseData, staffName: (_visit['staffName'] ?? widget.staff?.name ?? '').toString()),
                _title(tr('پێوانە بنەڕەتییەکانی جەستە'), Icons.monitor_heart),
                for (final e in _vitals.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: e.value,
                      builder: (context, val, _) {
                        final bad = CareService.isAbnormal(e.key, AppStore.normalizeDigits(val.text));
                        return TextField(
                          controller: e.value,
                          keyboardType: TextInputType.text,
                          style: bad ? const TextStyle(color: Colors.red, fontWeight: FontWeight.bold) : null,
                          decoration: InputDecoration(
                            labelText: _vitalLabels[e.key],
                            border: const OutlineInputBorder(),
                            isDense: true,
                            enabledBorder: bad ? const OutlineInputBorder(borderSide: BorderSide(color: Colors.red, width: 2)) : null,
                            suffixIcon: bad ? const Icon(Icons.warning_amber, color: Colors.red) : null,
                          ),
                        );
                      },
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
                _manualTravelPicker(),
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
                            // کرێی ڕێگا و سەحب خۆکارن؛ پەرستار ناتوانێت بیانگۆڕێت
                            readOnly: _bill[i].source == 'travel' || _bill[i].source == 'sample',
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(labelText: tr('دینار'), border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        if (_bill[i].source != 'travel' && _bill[i].source != 'sample')
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => setState(() => _bill.removeAt(i).dispose()),
                          )
                        else
                          const SizedBox(width: 48, child: Icon(Icons.lock, size: 18, color: Colors.grey)),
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
                // قەرز نییە: هەموو بڕەکە بە کاش وەردەگیرێت
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [
                    const Icon(Icons.payments, color: Colors.green),
                    const SizedBox(width: 8),
                    Expanded(child: Text(tr('💵 کاش — هەموو بڕەکە وەردەگیرێت: {0} دینار', [_billTotal.toStringAsFixed(0)]))),
                  ]),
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
