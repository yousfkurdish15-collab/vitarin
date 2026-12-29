// case_detail_screen.dart
// فایلی سەردان: یەک شاشە بۆ هەموو لایەنەکان، بەڵام هەر یەکەیان کاری جیاوازی هەیە:
//   نەخۆش:     تەنها دەیبینێت. ئەنجامی تاقیگە تەنها دوای بڵاوکردنەوەی بەڕێوەبەر.
//   بەڕێوەبەر: ناردنی ستاف، هەڵوەشاندنەوە، داخستن، و هەموو قۆناغەکانی تاقیگە.
//   ئادمین:    بینین بێ دەستکاری (ئەگەر بەڕێوەبەر ڕێگەی دابێت).
//   ستاف:      قبوڵکردن/ڕەتکردنەوە (٢٠ خولەک)، پاشان کارکردن لە فایلەکە. شوێنی نەخۆش تەنها
//              دوای قبوڵکردن و تا داخستنی سەردان پیشان دەدرێت. دوای داخستن فایلەکە لای دادەخرێت.
//   تاقیگە:    تۆمارکردنی ئەنجامی پشکنینەکان.

import 'dart:async';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'firebase_service.dart';
import 'visit_work_screen.dart';
import 'confirm_delete.dart';
import 'tr.dart';
import 'care_screens.dart';
import 'care_service.dart';
import 'admin_service.dart';
import 'resident_screens.dart';
import 'emergency_screens.dart';
import 'contact_service.dart';
import 'patient_extras.dart';
import 'lab_screens.dart';
import 'location_helper.dart';
import 'manager_delete.dart';
import 'manager_edit.dart';
import 'patient_private_screens.dart' show askAccountPassword;

enum CaseViewer { patient, manager, admin, staff, lab, doctor }

const Color _teal = Color(0xFF2C7A7B);

// Firestore نەخشەی ناوخۆیی وەک Map ـی گشتی دەگەڕێنێتەوە
Map<String, dynamic>? asStringMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;
List<Map<String, dynamic>> asMapList(dynamic v) =>
    v is List ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList() : <Map<String, dynamic>>[];

String caseStatusLabel(String status) => AppLocalization.get('case_status_$status');

Color caseStatusColor(String status) {
  switch (status) {
    case CaseStatus.newCase:
      return Colors.orange;
    case CaseStatus.assigned:
      return Colors.blue;
    case CaseStatus.followUp:
      return Colors.purple;
    default:
      return Colors.green;
  }
}

Widget caseStatusChip(String status) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: caseStatusColor(status).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(caseStatusLabel(status), style: TextStyle(color: caseStatusColor(status), fontWeight: FontWeight.bold, fontSize: 12)),
    );

String labStatusLabel(String s) => AppLocalization.get('lab_status_$s');

// دەقی بەدواداچوون بە زمانی ئێستا، بۆ نموونە: "چارەسەری ڕۆژانە · ٢ / ٧ ڕۆژ"
String followUpText(Map<String, dynamic>? fu, int visitCount) {
  if (fu == null) return AppLocalization.get('follow_up_none');
  final parts = <String>[Catalog.nameOf(Catalog.followUps, (fu['typeId'] ?? '').toString())];
  final days = (fu['days'] as num?)?.toInt() ?? 0;
  if (days > 0) {
    final from = (fu['fromVisit'] as num?)?.toInt() ?? visitCount;
    final done = (visitCount - from).clamp(0, days);
    parts.add('$done / $days ${AppLocalization.get('days_label')}');
  }
  final doctor = (fu['doctor'] ?? '').toString();
  if (doctor.isNotEmpty) parts.add('${AppLocalization.get('doctor_label')}: $doctor');
  final note = (fu['note'] ?? '').toString();
  if (note.isNotEmpty) parts.add(note);
  return parts.join(' · ');
}

// پێوانەکانی جەستە بە دێڕێک
String vitalsText(Map<String, dynamic>? v) {
  if (v == null) return '';
  final parts = <String>[];
  void add(String key, String label, [String unit = '']) {
    final val = (v[key] ?? '').toString().trim();
    if (val.isNotEmpty) parts.add('$label: $val$unit');
  }

  add('bp', 'BP');
  add('sugar', 'Sugar');
  add('pulse', 'Pulse');
  add('spo2', 'SpO₂', '%');
  add('resp', 'Resp');
  add('temp', 'Temp', '°');
  return parts.join(' · ');
}

// پێوانەکان بە ڕەنگ: ژمارەی ناڕێک بە سوور
class VitalsText extends StatelessWidget {
  final Map<String, dynamic>? v;
  final String prefix;
  const VitalsText(this.v, {super.key, this.prefix = ''});

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    if (prefix.isNotEmpty) spans.add(TextSpan(text: prefix));
    const labels = {'bp': ('BP', ''), 'sugar': ('Sugar', ''), 'pulse': ('Pulse', ''), 'spo2': ('SpO₂', '%'), 'resp': ('Resp', ''), 'temp': ('Temp', '°')};
    var first = true;
    for (final e in labels.entries) {
      final val = (v?[e.key] ?? '').toString().trim();
      if (val.isEmpty) continue;
      if (!first) spans.add(const TextSpan(text: ' · '));
      first = false;
      final bad = CareService.isAbnormal(e.key, val);
      spans.add(TextSpan(
        text: '${e.value.$1}: $val${e.value.$2}',
        style: bad ? const TextStyle(color: Colors.red, fontWeight: FontWeight.bold) : null,
      ));
    }
    return Text.rich(TextSpan(children: spans, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)));
  }
}

String medicationsText(List<Map<String, dynamic>> meds) => meds
    .map((m) => [m['name'], m['dose'], m['schedule'], m['by'] != null ? '(${m['by']})' : null]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(' '))
    .join('\n');

class CaseDetailScreen extends StatefulWidget {
  final String caseId;
  final CaseViewer viewer;
  final UserAccount? staffAccount; // بۆ ستاف و تاقیگە

  final DateTime? suggestedAppointment; // لە خشتەی فایلە چالاکەکانەوە
  final bool fromHistory; // وەک مێژوو کراوەتەوە (تەنها بینین)
  final bool unlocked; // نەخۆش: لە بەشی تایبەتی پرۆفایلەوە (بە پاسۆرد) کراوەتەوە

  const CaseDetailScreen({super.key, required this.caseId, required this.viewer, this.staffAccount, this.unlocked = false, this.suggestedAppointment, this.fromHistory = false});

  @override
  State<CaseDetailScreen> createState() => _CaseDetailScreenState();
}

class _CaseDetailScreenState extends State<CaseDetailScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _caseStream = FirebaseService.streamCase(widget.caseId);
  Stream<QuerySnapshot<Map<String, dynamic>>>? _allVisits;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _ownVisits;
  Timer? _clock;

  // یاسای ٢ کاتژمێر: پێش کاتی کردنەوە ستاف تەنها سەردانی خۆی دەبینێت
  bool _staffLocked(Map<String, dynamic> c) {
    final f = c['staffViewFrom'];
    return _isStaff && f is Timestamp && DateTime.now().isBefore(f.toDate());
  }

  // نەخۆش: سەردانەکان (کردار، تێبینی، پێوانە) تەنها ئەگەر بەڕێوەبەر ڕێگەی دابێت
  bool _patientMayViewVisits(Map<String, dynamic> c) => widget.unlocked && c['patientCanView'] == true;

  Stream<QuerySnapshot<Map<String, dynamic>>>? _visitsFor(Map<String, dynamic> c) {
    if (_isPatient && !_patientMayViewVisits(c)) return null;
    if (_staffLocked(c)) {
      return _ownVisits ??= FirebaseService.visitsOf(widget.caseId).where('staffUid', isEqualTo: FirebaseService.currentUid).snapshots();
    }
    return _allVisits ??= FirebaseService.streamVisits(widget.caseId);
  }
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _resultsStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _pricesStream;
  final Set<String> _expiryChecked = {};

  bool get _isManager => widget.viewer == CaseViewer.manager;
  // بەڕێوەبەری ڕاستەقینە (نەک ئادمین): سڕینەوە، پارە
  bool get _isRealManager => _isManager && !AdminMode.isAdmin;
  // بەڕێوەبەر، یان ئادمینێک کە ئەم دەسەڵاتەی هەیە
  bool _can(String perm) => _isManager && AdminMode.can(perm);
  bool get _isAdmin => widget.viewer == CaseViewer.admin;
  bool get _isStaff => widget.viewer == CaseViewer.staff;
  bool get _isLab => widget.viewer == CaseViewer.lab;
  bool get _isDoctor => widget.viewer == CaseViewer.doctor;
  bool get _isPatient => widget.viewer == CaseViewer.patient;

  // نرخی فەحس: بەڕێوەبەر، ئادمین، تاقیگە و ئەو پەرستارەی دەچێت بۆ سەردان (بڕیاری خاوەن پڕۆژە)
  bool get _canSeePrices {
    if (_isManager || _isAdmin || _isLab) return true;
    final role = widget.staffAccount?.staffRole ?? '';
    return _isStaff && (role == Catalog.roleNurse || role == Catalog.roleAdmin || role == Catalog.roleLab);
  }

  @override
  void initState() {
    super.initState();
    if (_canSeePrices) _pricesStream = FirebaseService.streamLabPrices();
    if (_isStaff) _clock = Timer.periodic(const Duration(minutes: 1), (_) { if (mounted) setState(() {}); });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _snack(String text, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      if (success != null && mounted) _snack(success, color: Colors.green);
    } catch (e) {
      if (mounted) _snack('${AppLocalization.get('generic_error')}\n$e', color: Colors.red);
    }
  }

  // ------------------------------------------------------------- هەڵبژاردنی ستاف (بۆ سەردان یان تاقیگە)
  Future<UserAccount?> _pickStaff({required String title, String? onlyRole}) {
    String? selectedUid;
    final staffFuture = FirebaseService.users.where('role', isEqualTo: 'staff').get();
    // ستافی ئەکتیڤ (خەفەر) لە سەرەوە و بە سەوز
    final dutyFuture = ContactService.onDuty.get().then((q) => {for (final d in q.docs) d.id: d.data()}).catchError((_) => <String, Map<String, dynamic>>{});
    return showDialog<UserAccount>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            child: FutureBuilder<Map<String, Map<String, dynamic>>>(
              future: dutyFuture,
              builder: (context, dutySnap) => FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
              future: staffFuture,
              builder: (context, snap) {
                if (snap.hasError) return Text(tr('هەڵە: {0}', [snap.error]));
                if (!snap.hasData) return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
                final duty = dutySnap.data ?? const <String, Map<String, dynamic>>{};
                bool on(String uid) => duty[uid] != null && ContactService.isDutyActive(duty[uid]!);
                final staff = snap.data!.docs
                    .map((d) => UserAccount.fromMap(d.id, d.data()))
                    .where((u) => u.status == 'approved' && !u.blocked && !u.deleted && !u.archived && (onlyRole == null || u.staffRole == onlyRole))
                    .toList()
                  ..sort((a, b) {
                    final x = (on(b.uid) ? 1 : 0).compareTo(on(a.uid) ? 1 : 0);
                    return x != 0 ? x : a.staffRole.compareTo(b.staffRole);
                  });
                if (staff.isEmpty) return Text(tr('هیچ ستافێکی گونجاو نییە.'));
                return ListView(
                  shrinkWrap: true,
                  children: [
                    for (final u in staff)
                      RadioListTile<String>(
                        value: u.uid,
                        groupValue: selectedUid,
                        activeColor: _teal,
                        title: Text(u.name, style: TextStyle(color: on(u.uid) ? Colors.green.shade800 : null, fontWeight: on(u.uid) ? FontWeight.bold : null)),
                        subtitle: Text('${Catalog.nameOf(Catalog.staffRoles, u.staffRole)}'
                            '${dutyLabel(duty[u.uid]).isNotEmpty ? '\n${dutyLabel(duty[u.uid])}' : ''}'),
                        onChanged: (v) => setDialogState(() => selectedUid = v),
                      ),
                  ],
                );
              },
            ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: selectedUid == null
                  ? null
                  : () async {
                      final doc = await FirebaseService.users.doc(selectedUid).get();
                      if (!dialogContext.mounted) return;
                      Navigator.pop(dialogContext, doc.exists ? UserAccount.fromMap(doc.id, doc.data()!) : null);
                    },
              child: Text(tr('هەڵبژاردن'), style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // بەڕێوەبەر: ناردن، لەگەڵ دیاریکردنی ئەوەی کام مێژوو ستاف ببینێت
  Future<void> _dispatch(Map<String, dynamic> c, int visitCount) async {
    final staff = await _pickStaff(title: tr('ناردن بۆ ستاف'));
    if (staff == null || !mounted) return;

    final history = await FirebaseService.recentHistoryOf((c['patientUid'] ?? '').toString(), widget.caseId);
    if (!mounted) return;
    bool includeHistory = true;
    bool emergency = false;
    DateTime? appointment = widget.suggestedAppointment;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(tr('ناردن بۆ {0}', [staff.name])),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('ستاف لە ماوەی {0} خولەکدا دەبێت قبوڵی بکات، ئەگەرنا بە خۆکار ڕەتدەکرێتەوە.', [FirebaseService.responseMinutes])),
              const SizedBox(height: 10),
              CheckboxListTile(
                value: includeHistory,
                activeColor: _teal,
                contentPadding: EdgeInsets.zero,
                title: Text(tr('پیشاندانی مێژووی ٢ ڕۆژی کۆتایی نەخۆش ({0} فایل)', [history.length])),
                subtitle: Text(tr('پێوانەکان، دەرمان و بەدواداچوون')),
                onChanged: history.isEmpty ? null : (v) => setDialogState(() => includeHistory = v ?? false),
              ),
              CheckboxListTile(
                value: emergency,
                activeColor: Colors.red,
                contentPadding: EdgeInsets.zero,
                title: Text(tr('🚨 فریاکەوتنە (کرێی زیادەی فریاکەوتن)')),
                onChanged: (v) => setDialogState(() => emergency = v ?? false),
              ),
              // کاتی سەردان (بۆ بەدواداچوون): فایلەکە ٢ کاتژمێر پێشتر بۆ ستاف دەکرێتەوە
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule, color: _teal),
                title: Text(appointment == null ? tr('کاتی سەردان (ئارەزوومەندانە)') : AppStore.formatDate(appointment!)),
                subtitle: Text(tr('ئەگەر دیاری بکەیت، فایلەکە {0} کاتژمێر پێش ئەو کاتە بۆ ستاف دەکرێتەوە.', [FirebaseService.staffOpenHoursBefore]),
                    style: const TextStyle(fontSize: 12)),
                trailing: appointment == null
                    ? null
                    : IconButton(icon: const Icon(Icons.clear), onPressed: () => setDialogState(() => appointment = null)),
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: now.add(const Duration(days: 1)),
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 60)),
                  );
                  if (d == null || !context.mounted) return;
                  final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 10, minute: 0));
                  if (t == null) return;
                  setDialogState(() => appointment = DateTime(d.year, d.month, d.day, t.hour, t.minute));
                },
              ),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('ناردن'), style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    _run(
      () => FirebaseService.dispatchVisit(
        caseId: widget.caseId,
        visitCount: visitCount,
        staff: staff,
        staffRoleName: Catalog.nameOf(Catalog.staffRoles, staff.staffRole, 'ku'),
        history: includeHistory ? history : const [],
        patientName: (c['patientName'] ?? '').toString(),
        appointmentAt: appointment,
        emergency: emergency,
      ),
      success: tr('نێردرا بۆ {0} ✓', [staff.name]),
    );
  }

  Future<void> _sendToLab(Map<String, dynamic> c) async {
    final labStaff = await _pickStaff(title: tr('ناردن بۆ تاقیگە'), onlyRole: Catalog.roleLab);
    if (labStaff == null) return;
    _run(
      () => FirebaseService.approveForLab(caseId: widget.caseId, labStaff: labStaff, patientName: (c['patientName'] ?? '').toString()),
      success: tr('نێردرا بۆ تاقیگە ✓'),
    );
  }

  void _confirm(String title, String message, Color color, Future<void> Function() action, String success) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: color),
            onPressed: () {
              Navigator.pop(dialogContext);
              _run(action, success: success);
            },
            child: Text(tr('بەڵێ'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- ستاف: قبوڵکردن / ڕەتکردنەوە
  Future<void> _accept(Map<String, dynamic> c, int visitCount) async {
    // Ready now، یان کاتێکی داهاتوو
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(tr('قبوڵکردنی داواکاری')),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'now'),
            child: ListTile(leading: Icon(Icons.directions_run, color: _teal), title: Text(tr('ئێستا ئامادەم (Ready now)'))),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'later'),
            child: ListTile(leading: Icon(Icons.schedule, color: _teal), title: Text(tr('کاتێکی داهاتوو دیاری دەکەم'))),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    DateTime? readyAt;
    if (choice == 'later') {
      final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1))));
      if (time == null || !mounted) return;
      final now = DateTime.now();
      readyAt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
      if (readyAt.isBefore(now)) readyAt = readyAt.add(const Duration(days: 1));
    }
    // شوێنی پەرستار بۆ هەژمارکردنی کرێی ڕێگا تا ماڵی نەخۆش
    final pos = await getCurrentPositionOrShowError(context);
    if (!mounted) return;
    _run(
      () => FirebaseService.respondToVisit(
        caseId: widget.caseId,
        visitId: (c['currentVisitId'] ?? '').toString(),
        visitCount: visitCount,
        accept: true,
        readyNow: choice == 'now',
        readyAt: readyAt,
        startLat: pos?.latitude,
        startLng: pos?.longitude,
        staffName: widget.staffAccount?.name ?? '',
        patientName: (c['patientName'] ?? '').toString(),
      ),
      success: tr('قبوڵ کرا ✓'),
    );
  }

  void _reject(Map<String, dynamic> c, int visitCount) {
    _confirm(
      tr('ڕەتکردنەوەی داواکاری'),
      tr('دڵنیای لە ڕەتکردنەوە؟ بەڕێوەبەر ئاگادار دەکرێتەوە.'),
      Colors.red,
      () async {
        await FirebaseService.respondToVisit(
          caseId: widget.caseId,
          visitId: (c['currentVisitId'] ?? '').toString(),
          visitCount: visitCount,
          accept: false,
          staffName: widget.staffAccount?.name ?? '',
          patientName: (c['patientName'] ?? '').toString(),
        );
        if (mounted) Navigator.pop(context);
      },
      tr('ڕەتکرایەوە'),
    );
  }

  // ------------------------------------------------------------- تاقیگە: تۆمارکردنی ئەنجام
  void _enterResults(Map<String, dynamic> c) {
    final tests = ((c['labTests'] as List?) ?? const []).map((e) => e.toString()).toList();
    final controllers = {for (final t in tests) t: TextEditingController()};
    final noteController = TextEditingController();
    bool saving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(tr('ئەنجامی پشکنینەکان')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final t in tests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: controllers[t],
                        decoration: InputDecoration(labelText: t, border: const OutlineInputBorder()),
                      ),
                    ),
                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    decoration: InputDecoration(labelText: tr('تێبینی تاقیگە'), border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: saving
                  ? null
                  : () async {
                      final results = {for (final t in tests) t: controllers[t]!.text.trim()};
                      if (results.values.any((v) => v.isEmpty)) {
                        _snack(tr('تکایە ئەنجامی هەموو پشکنینەکان بنووسە'), color: Colors.orange);
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        await FirebaseService.submitLabResults(
                          caseId: widget.caseId,
                          results: results,
                          note: noteController.text.trim(),
                          patientName: (c['patientName'] ?? '').toString(),
                        );
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        if (mounted) _snack(tr('ئەنجامەکان نێردران بۆ بەڕێوەبەر ✓'), color: Colors.green);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (mounted) _snack(tr('هەڵە: {0}', [e]), color: Colors.red);
                      }
                    },
              child: Text(tr('ناردن'), style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- پیشاندان
  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 110, child: Text('$label:', style: const TextStyle(color: Colors.grey))),
            Expanded(child: Text(value.isEmpty ? '-' : value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );

  Widget _section(String title, IconData icon, Color color, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [Icon(icon, color: color, size: 20), SizedBox(width: 6), Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color))]),
              SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      );

  Widget _photos(dynamic list) {
    final photos = (list is List) ? list.whereType<Blob>().map((b) => b.bytes).toList() : <Uint8List>[];
    if (photos.isEmpty) return SizedBox();
    return Padding(
      padding: EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in photos)
            GestureDetector(
              onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(p)))),
              child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(p, width: 70, height: 70, fit: BoxFit.cover)),
            ),
        ],
      ),
    );
  }

  static Map<String, String> get _sectionNoteNames => {
    'vitals': tr('تێبینی پێوانەکان'),
    'procedures': tr('تێبینی کردارەکان'),
    'meds': tr('تێبینی دەرمان'),
    'lab': tr('تێبینی تاقیگە'),
    'photos': tr('تێبینی وێنەکان'),
  };

  Widget _sectionNotesView(dynamic notes) {
    if (notes is! Map) return const SizedBox.shrink();
    final lines = [
      for (final e in _sectionNoteNames.entries)
        if ((notes[e.key] ?? '').toString().trim().isNotEmpty) '${e.value}: ${notes[e.key]}',
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return _row(tr('تێبینییەکان'), lines.join('\n'));
  }

  Widget _lateNoteView(String visitId) => FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseService.lateNotes.doc(visitId).get(),
        builder: (context, snap) {
          final d = snap.data?.data();
          if (d == null) return const SizedBox.shrink();
          final reason = (d['reason'] ?? '').toString();
          return _row(tr('هۆکاری ستاف'), reason.isEmpty ? tr('⏳ {0} هێشتا هۆکاری نەنووسیوە', [d['staffName'] ?? '']) : '${d['staffName'] ?? ''}: $reason');
        },
      );

  Widget _billingView(String visitId) => FutureBuilder<Map<String, dynamic>?>(
        future: FirebaseService.loadBilling(widget.caseId, visitId),
        builder: (context, snap) {
          final b = snap.data;
          if (b == null) return const SizedBox.shrink();
          final items = asMapList(b['items']);
          final total = FirebaseService.billingTotal(b);
          final received = (b['received'] as num?) ?? 0;
          final text = [
            for (final i in items) '${i['name']}: ${((i['amount'] as num?) ?? 0).toStringAsFixed(0)}',
            tr('کۆی گشتی: {0} · وەرگیراو: {1}{2}', [total.toStringAsFixed(0), received.toStringAsFixed(0), total - received > 0 ? ' · ${tr('ماوە: {0} دینار', [(total - received).toStringAsFixed(0)])}' : '']),
            if ((b['receiptNo'] ?? '').toString().isNotEmpty) tr('واسڵ: {0}', [b['receiptNo']]),
            if ((b['note'] ?? '').toString().isNotEmpty) tr('تێبینی: {0}', [b['note']]),
          ].join('\n');
          return _row(tr('حسابات (دینار)'), text);
        },
      );

  Widget _visitCard(Map<String, dynamic> v, {String visitId = ''}) {
    final status = (v['status'] ?? '').toString();
    final response = (v['response'] ?? '').toString();
    final fu = asStringMap(v['followUp']);
    final procedures = asMapList(v['procedures']);
    final meds = asMapList(v['medications']);
    final payment = asStringMap(v['payment']);
    final showMoney = _isRealManager || _isAdmin;

    String statusText;
    if (response == VisitResponse.autoRejected) {
      statusText = AppLocalization.get('visit_auto_rejected');
    } else if (response == VisitResponse.rejected) {
      statusText = AppLocalization.get('visit_rejected');
    } else if (status == 'cancelled') {
      statusText = AppLocalization.get('visit_cancelled');
    } else if (status == 'open') {
      statusText = AppLocalization.get(response == VisitResponse.pending ? 'visit_waiting_response' : 'visit_open');
    } else {
      statusText = AppLocalization.get('visit_closed');
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('${AppLocalization.get('visit_day')} ${v['dayNumber']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: _teal, fontSize: 15)),
                ),
                Text(statusText, style: TextStyle(color: status == 'open' ? Colors.blue : Colors.grey)),
                if (_isRealManager && visitId.isNotEmpty && ManagerSession.canDelete) ...[
                  IconButton(
                    icon: const Icon(Icons.edit, color: _teal),
                    tooltip: tr('دەستکاری سەردان'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => ManagerEditScreen(ref: FirebaseService.visitsOf(widget.caseId).doc(visitId), what: 'سەردان'))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.receipt_long, color: Colors.orange),
                    tooltip: tr('دەستکاری حساباتی سەردان'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => ManagerEditScreen(ref: FirebaseService.billingOf(widget.caseId).doc(visitId), what: 'حساباتی سەردان'))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_forever, color: Colors.red),
                    tooltip: tr('سڕینەوەی ئەم سەردانە'),
                    onPressed: () async {
                      if (!await confirmManagerDelete(context, tr('سەردانی ڕۆژی {0} لەگەڵ حساباتەکەی دەسڕدرێتەوە.', [v['dayNumber'] ?? '']))) return;
                      _run(() async {
                        try {
                          await FirebaseService.billingOf(widget.caseId).doc(visitId).delete();
                        } catch (_) {}
                        await FirebaseService.visitsOf(widget.caseId).doc(visitId).delete();
                        await FirebaseService.audit('سڕینەوەی سەردان', '${v['staffName'] ?? ''} · ڕۆژی ${v['dayNumber'] ?? ''}', targetId: widget.caseId);
                      }, success: tr('سڕایەوە ✓'));
                    },
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            _row(AppLocalization.get('staff_label'), '${v['staffName'] ?? ''} (${v['staffRole'] ?? ''})'),
            _row(AppLocalization.get('created_label'), AppStore.formatTimestamp(v['closedAt'] ?? v['openedAt'] ?? v['dispatchedAt'])),
            if (v['readyNow'] == false && v['readyAt'] != null) _row(AppLocalization.get('ready_at_label'), AppStore.formatTimestamp(v['readyAt'])),
            if (vitalsText(asStringMap(v['vitals'])).isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 110, child: Text('${AppLocalization.get('vitals_label')}:', style: const TextStyle(color: Colors.grey))),
                    Expanded(child: VitalsText(asStringMap(v['vitals']))),
                  ],
                ),
              ),
            if (procedures.isNotEmpty)
              _row(
                AppLocalization.get('procedures_label'),
                procedures
                    .map((p) => '${Catalog.nameOf(Catalog.procedures, (p['id'] ?? '').toString())}${(p['note'] ?? '').toString().isNotEmpty ? ' — ${p['note']}' : ''}')
                    .join('\n'),
              ),
            if (meds.isNotEmpty) _row(AppLocalization.get('medications_label'), medicationsText(meds)),
            if ((v['note'] ?? '').toString().isNotEmpty) _row(AppLocalization.get('visit_note'), v['note'].toString()),
            if (status == 'closed') _row(AppLocalization.get('follow_up_label'), followUpText(fu, (v['dayNumber'] as num?)?.toInt() ?? 0)),
            if (showMoney && payment != null)
              _row(tr('پارەدان'), tr('کۆی گشتی: {0} · وەرگیراو: {1}{2}', [payment['total'] ?? 0, payment['received'] ?? 0, (payment['note'] ?? '').toString().isNotEmpty ? '\n${payment['note']}' : ''])),
            // حسابات: تەنها بەڕێوەبەر و ئادمین (نەخۆش هەرگیز)
            if (showMoney && visitId.isNotEmpty) _billingView(visitId),
            if (!_isPatient) _sectionNotesView(v['sectionNotes']),
            if (v['autoClosed'] == true && !_isPatient) _row(tr('داخستن'), tr('⏱ بە خۆکار داخرا ({0} خولەک دوای واسڵ)', [FirebaseService.closeMinutes])),
            if (v['autoClosed'] == true && (_isRealManager || _isAdmin) && visitId.isNotEmpty) _lateNoteView(visitId),
            if (v['lateClose'] == true && !_isPatient)
              _row(tr('دواکەوتن'), tr('دوای {0} خولەک داخرا: {1}', [FirebaseService.closeMinutes, v['lateReason'] ?? ''])),
            if (!_isPatient) _photos(v['photos']),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _teal,
        title: Text(AppLocalization.get('case_file_title')),
        centerTitle: true,
        actions: [
          if (_isRealManager && ManagerSession.canDelete)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: tr('دەستکاری ئەم فایلە'),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => ManagerEditScreen(ref: FirebaseService.cases.doc(widget.caseId), what: 'فایل'))),
            ),
          if (_isRealManager)
            IconButton(
              icon: const Icon(Icons.delete_forever),
              tooltip: tr('سڕینەوەی ئەم فایلە'),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final nav = Navigator.of(context);
                try {
                  final data = (await FirebaseService.cases.doc(widget.caseId).get()).data() ?? {};
                  if (!context.mounted) return;
                  final name = (data['patientName'] ?? '').toString();
                  final choice = await askTrash(context,
                      title: tr('فایلی {0}', [name]),
                      canArchive: data['archived'] != true,
                      deleteInfo: tr('ئەم فایلە لەگەڵ هەموو سەردان، حسابات، تاقیگە و پارەدانەکانی دەسڕدرێتەوە.'));
                  if (choice == null) return;
                  if (choice == TrashChoice.archive) {
                    await FirebaseService.archiveCase(widget.caseId, name, true);
                  } else {
                    await FirebaseService.deleteCaseCompletely(widget.caseId, name);
                  }
                  messenger.showSnackBar(SnackBar(
                      content: Text(choice == TrashChoice.archive ? tr('خرایە ئەرشیف ✓') : tr('فایلەکە سڕایەوە')), backgroundColor: Colors.green));
                  nav.pop();
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
                }
              },
            ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _caseStream,
        builder: (context, snapshot) {
          // بۆ ستاف: دوای داخستن، Firestore ڕێگەی خوێندنەوە نادات
          if (snapshot.hasError || (snapshot.hasData && !snapshot.data!.exists)) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  (_isStaff || _isLab) ? tr('ئەم فایلە لای تۆ داخراوە.') : '${AppLocalization.get('generic_error')}\n${snapshot.error ?? ''}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: _teal));

          final c = snapshot.data!.data()!;
          final status = (c['status'] ?? CaseStatus.newCase).toString();
          final visitCount = (c['visitCount'] as num?)?.toInt() ?? 0;
          final fu = asStringMap(c['followUp']);
          final isLabCase = c['type'] == 'lab';
          final labStatus = (c['labStatus'] ?? '').toString();
          final diseases = (c['chronicDiseases'] as List?)?.map((e) => Catalog.nameOf(Catalog.diseases, e.toString())).join(tr('، ')) ?? '';
          final myId = FirebaseService.currentUid;
          final iAmAssigned = _isStaff && c['assignedStaffUid'] == myId && (c['currentVisitId'] ?? '').toString().isNotEmpty;

          if (isLabCase && (labStatus == LabStatus.resultsReceived || labStatus == LabStatus.resultApproved || labStatus == LabStatus.released)) {
            if (!_isStaff && (!_isPatient || (labStatus == LabStatus.released && widget.unlocked))) {
              _resultsStream ??= FirebaseService.streamLabResults(widget.caseId);
            }
          }

          final staffLocked = _staffLocked(c);
          final visitsStream = _visitsFor(c);
          final timeline = asMapList(c['patientTimeline']);
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: visitsStream,
            builder: (context, vs) {
              final visits = vs.hasData ? vs.data!.docs : <QueryDocumentSnapshot<Map<String, dynamic>>>[];
              QueryDocumentSnapshot<Map<String, dynamic>>? currentVisit;
              for (final v in visits) {
                if (v.id == c['currentVisitId']) currentVisit = v;
              }
              final cv = currentVisit?.data();
              final response = (cv?['response'] ?? '').toString();
              final accepted = response == VisitResponse.accepted;

              // یاسای ٢٠ خولەک (نموونە): بەڕێوەبەر کە فایلەکە دەکاتەوە، وەڵامی بەسەرچوو ڕەتدەکرێتەوە
              if (_isRealManager && currentVisit != null && cv != null && !_expiryChecked.contains(currentVisit.id)) {
                _expiryChecked.add(currentVisit.id);
                FirebaseService.autoRejectIfExpired(caseId: widget.caseId, visitId: currentVisit.id, visit: cv, visitCount: visitCount);
                // یاسای ١٥ خولەک: داخستنی خۆکار
                FirebaseService.autoCloseIfExpired(caseId: widget.caseId, caseData: c, visitId: currentVisit.id, visitData: cv);
              }

              // ستاف: تەنها سەردانەکانی ٢ ڕۆژی کۆتایی (بەپێی بڕیاری خاوەن پڕۆژە)
              final since = DateTime.now().subtract(const Duration(hours: FirebaseService.staffHistoryHours));
              final shownVisits = visits.where((v) {
                if (!_isLab) return true; // بڕیاری 2026-12-28: ستافی سەردان هەموو مێژووەکە دەبینێت
                final t = v.data()['closedAt'] ?? v.data()['dispatchedAt'];
                return v.id == c['currentVisitId'] || (t is Timestamp && t.toDate().isAfter(since));
              }).toList();

              final respondBy = cv?['respondBy'];
              final minutesLeft = respondBy is Timestamp ? respondBy.toDate().difference(DateTime.now()).inMinutes : 0;
              // شوێنی نەخۆش بۆ ستاف تەنها لە کاتی سەردانی چالاکدا (دوای قبوڵکردن)
              final showLocation = !_isLab && (!_isStaff || (iAmAssigned && accepted));

              return ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text((c['service'] ?? '').toString(),
                                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _teal)),
                              ),
                              caseStatusChip(status),
                            ],
                          ),
                          const Divider(height: 20),
                          _row(AppLocalization.get('patient_name_label'), (c['patientName'] ?? '').toString()),
                          if ((c['relation'] ?? 'self') != 'self')
                            _row(tr('داواکار'), tr('{0} — نەخۆش {1}یەتی', [c['accountName'] ?? '', relationLabelOther((c['relation'] ?? '').toString())])),
                          _row(AppLocalization.get('age'), (c['age'] ?? '').toString()),
                          _row(AppLocalization.get('gender'), AppLocalization.get((c['gender'] ?? '').toString())),
                          _row(AppLocalization.get('chronic_diseases'), diseases),
                          if (!_isLab) _row(AppLocalization.get('blood_group'), (c['bloodGroup'] ?? '').toString()),
                          if (showLocation) _row(AppLocalization.get('phone_label'), (c['phone'] ?? '').toString()),
                          if (showLocation) _row(AppLocalization.get('location_label'), (c['location'] ?? '').toString()),
                          if (showLocation && !_isPatient) OpenMapButton((c['location'] ?? '').toString()),
                          if (c['requestedDate'] != null)
                            _row(AppLocalization.get('requested_time_label'),
                                '${AppStore.formatDay(c['requestedDate'])} · ${(c['requestedHour'] ?? '').toString().padLeft(2, '0')}:00'),
                          _row(AppLocalization.get('created_label'), AppStore.formatTimestamp(c['createdAt'])),
                          if (!_isPatient && c['appointmentAt'] is Timestamp) _row(tr('کاتی سەردان'), AppStore.formatTimestamp(c['appointmentAt'])),
                          if (_isManager) _row(tr('هەڵدەگیرێت تا'), AppStore.formatDay(c['retainUntil'])),
                          if (status == CaseStatus.assigned && !_isPatient) _row(AppLocalization.get('staff_label'), (c['assignedStaffName'] ?? '').toString()),
                          if (_isStaff && !accepted)
                            Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text(tr('📍 ناونیشان و ژمارەی نەخۆش دوای قبوڵکردن پیشان دەدرێن.'), style: TextStyle(color: Colors.grey, fontSize: 12)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // هەستیاری: بە سوور بۆ ستاف، دکتۆر و بەڕێوەبەر
                  if (!_isPatient) AllergyBanner(c['allergies']),

                  if (staffLocked)
                    Card(
                      color: const Color(0xFFFFF7E6),
                      child: ListTile(
                        leading: const Icon(Icons.lock_clock, color: Colors.orange),
                        title: Text(tr('فایلی نەخۆش لە {0} بۆت دەکرێتەوە', [AppStore.formatTimestamp(c['staffViewFrom'])]),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(tr('{0} کاتژمێر پێش کاتی سەردان. ئێستا دەتوانیت وەڵامی داواکارییەکە بدەیتەوە.', [FirebaseService.staffOpenHoursBefore])),
                      ),
                    ),

                  // مێژووی نەخۆش: هەموو فایلە پێشووەکان
                  if (!_isPatient && !_isLab && !widget.fromHistory && !staffLocked)
                    PatientHistorySection(
                      patientUid: (c['patientUid'] ?? '').toString(),
                      currentCaseId: widget.caseId,
                      viewer: widget.viewer,
                      staffAccount: widget.staffAccount,
                      subjectKey: (c['subjectKey'] ?? 'self').toString(),
                    ),
                  if (widget.fromHistory)
                    Card(
                      color: const Color(0xFFEDF2F7),
                      child: ListTile(
                        leading: const Icon(Icons.history, color: Colors.blueGrey),
                        title: Text(tr('فایلی پێشووی نەخۆش (تەنها بۆ بینین)')),
                      ),
                    ),
                  // پلانی فایلی چالاک (داواکاری پەرستار ← ڕەزامەندی بەڕێوەبەر)
                  if ((_isManager || _isAdmin || _isDoctor || (_isStaff && !staffLocked)) && c['carePlan'] is Map && status != CaseStatus.closed)
                    CarePlanCard(
                      caseId: widget.caseId,
                      c: c,
                      isManager: _can(AdminPerm.activeCare),
                      run: (action, success) => _run(action, success: success),
                      onReject: () => _confirm(
                        tr('ڕەتکردنەوە'),
                        tr('داواکارییەکە ڕەتبکرێتەوە و فایلەکە دابخرێت؟'),
                        Colors.red,
                        () => FirebaseService.closeCase(widget.caseId),
                        tr('فایلەکە داخرا ✓'),
                      ),
                    ),
                  // چارەسەرەکان و ژەمە دراوەکان؛ دکتۆر دەتوانێت بیگۆڕێت (بە ڕەزامەندی بەڕێوەبەر)
                  if (_isManager || _isAdmin || _isDoctor || (_isStaff && !staffLocked))
                    CareTreatmentSection(
                      caseId: widget.caseId,
                      c: c,
                      isManager: _can(AdminPerm.doctorRequests),
                      isDoctor: _isDoctor && c['careDoctorAccessUid'] == myId && c['type'] != 'lab',
                      myName: widget.staffAccount?.name ?? '',
                    ),
                  if ((_isManager || _isDoctor) && c['type'] != 'lab')
                    CareLabRequestsSection(
                      caseId: widget.caseId,
                      c: c,
                      isManager: _can(AdminPerm.doctorRequests),
                      isDoctor: _isDoctor && c['careDoctorAccessUid'] == myId && status != CaseStatus.closed,
                      myName: widget.staffAccount?.name ?? '',
                    ),
                  // ئاگادارکردنەوەی مەترسی، پرسیار و ڕەچەتەی دکتۆر، پوختەی کۆتایی
                  if (_isManager || _isAdmin || _isDoctor || (_isStaff && !staffLocked)) ...[
                    CareAlertsCard(caseId: widget.caseId),
                    CareQuestionsSection(
                      caseId: widget.caseId,
                      c: c,
                      canAsk: _isManager || (_isStaff && c['assignedStaffUid'] == myId && !widget.fromHistory),
                      isDoctor: _isDoctor && c['careDoctorAccessUid'] == myId,
                      myName: widget.staffAccount?.name ?? '',
                    ),
                    if (_isManager || _isAdmin || _isDoctor)
                      PrescriptionsSection(
                        caseId: widget.caseId,
                        c: c,
                        isManager: _can(AdminPerm.doctorRequests),
                        isDoctor: _isDoctor && c['careDoctorAccessUid'] == myId && !widget.fromHistory,
                        myName: widget.staffAccount?.name ?? '',
                      ),
                    DoctorSummarySection(
                      caseId: widget.caseId,
                      c: c,
                      isManager: _can(AdminPerm.doctorRequests),
                      isDoctor: _isDoctor && c['careDoctorAccessUid'] == myId && !widget.fromHistory,
                      myName: widget.staffAccount?.name ?? '',
                    ),
                  ],
                  // دکتۆری خولاوە: داواکاری پەرستار ← ڕەزامەندی بەڕێوەبەر/ئادمین
                  if (_isManager && c['residentRequest'] is Map)
                    ResidentRequestCard(caseId: widget.caseId, c: c, canDecide: _can(AdminPerm.dispatch)),
                  if (_isRealManager && c['activeCare'] == true && status != CaseStatus.closed && (c['careDoctorAccessUid'] ?? '').toString().isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: LinkResidentButton(caseId: widget.caseId, c: c)),
                  if (_isManager && (c['careDoctorAccessUid'] ?? '').toString().isNotEmpty)
                    Card(
                      color: const Color(0xFFEFF6FF),
                      child: ListTile(
                        leading: const Icon(Icons.medical_information, color: _teal),
                        title: Text(tr('🩺 پەیوەست بە د. {0}', [c['careDoctorName'] ?? ''])),
                        subtitle: Text(c['doctorUntil'] is Timestamp
                            ? tr('پەیوەندی کۆتایی هات؛ تا {0} دەیبینێت', [AppStore.formatTimestamp(c['doctorUntil'])])
                            : tr('دکتۆرەکە ئەم فایلە و مێژووی نەخۆش دەبینێت.')),
                        trailing: c['doctorUntil'] is Timestamp || !_can(AdminPerm.doctorLinks)
                            ? null
                            : TextButton(
                                onPressed: () => _confirm(
                                  tr('کۆتاییهێنان بە پەیوەندی'),
                                  tr('پەیوەندی د. {0} بەم نەخۆشەوە کۆتایی بێت؟ {1} کاتژمێری تر دەیبینێت.', [c['careDoctorName'] ?? '', CareService.doctorHoursAfterClose]),
                                  Colors.red,
                                  () => CareService.endDoctorLink(widget.caseId, c),
                                  tr('پەیوەندییەکە کۆتایی هات ✓'),
                                ),
                                child: Text(tr('کۆتاییهێنان'), style: const TextStyle(color: Colors.red)),
                              ),
                      ),
                    ),
                  if (_can(AdminPerm.activeCare) && c['activeCare'] == true && status != CaseStatus.closed)
                    Card(
                      color: const Color(0xFFE6FFFA),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.monitor_heart, color: _teal),
                            title: Text(tr('فایلی چاودێری چالاک'), style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(tr('لە بەشی فایلەکانی نەخۆشدا دەردەکەوێت.')),
                          ),

                          SwitchListTile(
                            activeThumbColor: _teal,
                            value: c['patientCanView'] == true,
                            title: Text(tr('نەخۆش بتوانێت ناوەڕۆکی فایلەکە ببینێت')),
                            subtitle: Text(tr('بە بێ ڕەزامەندی تۆ، لای نەخۆش قوفڵ دەمێنێتەوە.')),
                            onChanged: (v) => _run(() => FirebaseService.setPatientCanView(widget.caseId, v, patientName: (c['patientName'] ?? '').toString()),
                                success: v ? tr('نەخۆش دەتوانێت ببینێت ✓') : tr('لای نەخۆش قوفڵ کرا ✓')),
                          ),
                        ],
                      ),
                    ),

                  // نەخۆش: تەنها کات، چارەسەر و دەرمان (کردار و تێبینی لای ئەرشیفی بەڕێوەبەرە)
                  if (_isPatient && !isLabCase)
                    _section(tr('چارەسەر و دەرمانەکانم'), Icons.event_note, _teal, [
                      if (timeline.isEmpty)
                        Text(tr('هێشتا هیچ سەردانێک تەواو نەبووە.'), style: const TextStyle(color: Colors.grey))
                      else
                        for (final t in timeline.reversed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              '🕒 ${AppStore.formatTimestamp(t['at'])} · ${t['service'] ?? ''}'
                              '${asMapList(t['medications']).isNotEmpty ? '\n💊 ${medicationsText(asMapList(t['medications']))}' : ''}',
                            ),
                          ),
                    ]),
                  if (_isPatient && isLabCase && labStatus == LabStatus.released && !widget.unlocked)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.lock, color: _teal),
                        title: Text(tr('ئەنجامەکان ئامادەن')),
                        subtitle: Text(tr('دەستی لێ بدە و پاسۆردەکەت بنووسە بۆ بینینی ئەنجامەکان.')),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () async {
                          final nav = Navigator.of(context);
                          if (await askAccountPassword(context)) {
                            nav.pushReplacement(MaterialPageRoute(
                                builder: (_) => CaseDetailScreen(caseId: widget.caseId, viewer: CaseViewer.patient, unlocked: true)));
                          }
                        },
                      ),
                    ),

                  if (fu != null && !staffLocked)
                    Card(
                      color: const Color(0xFFF3E8FF),
                      child: ListTile(
                        leading: const Icon(Icons.event_repeat, color: Colors.purple),
                        title: Text(AppLocalization.get('follow_up_label'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(followUpText(fu, visitCount)),
                      ),
                    ),

                  // دەرمانەکان (لەلایەن دکتۆری پسپۆڕەوە) و دوایین پێوانەکان
                  if (asMapList(c['medications']).isNotEmpty && !_isLab && !_isPatient && !staffLocked)
                    _section(AppLocalization.get('medications_label'), Icons.medication, Colors.teal, [Text(medicationsText(asMapList(c['medications'])))]),
                  if (vitalsText(asStringMap(c['lastVitals'])).isNotEmpty && !_isLab && !_isPatient && !staffLocked)
                    _section(AppLocalization.get('last_vitals_label'), Icons.monitor_heart, Colors.redAccent, [VitalsText(asStringMap(c['lastVitals']))]),

                  // مێژووی ٢ ڕۆژ کە بەڕێوەبەر ڕێگەی داوە ستاف ببینێت
                  if (_isStaff && !staffLocked && asMapList(c['history']).isNotEmpty)
                    _section(tr('مێژووی ٢ ڕۆژی کۆتایی'), Icons.history, Colors.blueGrey, [
                      for (final h in asMapList(c['history']))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '${AppStore.formatTimestamp(h['date'])} · ${h['service']}'
                            '${vitalsText(asStringMap(h['vitals'])).isNotEmpty ? '\n${vitalsText(asStringMap(h['vitals']))}' : ''}'
                            '${asMapList(h['medications']).isNotEmpty ? '\n${medicationsText(asMapList(h['medications']))}' : ''}',
                          ),
                        ),
                    ]),

                  // ---------------- تاقیگە
                  if (isLabCase)
                    _section(AppLocalization.get('lab_tests_label'), Icons.science, _teal, [
                      if (labStatus.isNotEmpty) Text(labStatusLabel(labStatus), style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      if (_pricesStream != null)
                        _LabPricesList(
                          stream: _pricesStream!,
                          testNames: ((c['labTests'] as List?) ?? const []).map((e) => e.toString()).toList(),
                          testIds: ((c['labTestIds'] as List?) ?? const []).map((e) => e.toString()).toList(),
                        )
                      else
                        Text(((c['labTests'] as List?) ?? const []).join(tr('، '))),
                      if (_resultsStream != null)
                        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                          stream: _resultsStream,
                          builder: (context, rs) {
                            final r = rs.data?.data();
                            if (r == null) return const SizedBox();
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(children: [
                                    Expanded(child: Text(AppLocalization.get('lab_results_label'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal))),
                                    if (_isRealManager && ManagerSession.canDelete)
                                      ManagerEditButton(ref: FirebaseService.labResultsOf(widget.caseId), what: 'ئەنجامی تاقیگە'),
                                  ]),
                                  LabResultsView(
                                    r: r,
                                    forPatient: _isPatient,
                                    hasSpecialist: (c['careDoctorAccessUid'] ?? '').toString().isNotEmpty,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      // نموونەی تاقیگە (ڕێگای نوێ: کۆدی نموونە)
                      if (_isManager || _isAdmin)
                        ManagerLabCard(
                          caseId: widget.caseId,
                          c: c,
                          canAct: _can(AdminPerm.lab),
                          realManager: _isRealManager,
                          pickNurse: () => _pickStaff(title: tr('پەرستار بۆ دووبارە وەرگرتنی نموونە'), onlyRole: Catalog.roleNurse),
                        ),
                      // کارەکانی بەڕێوەبەر لە تاقیگە (فایلی کۆن بێ کۆدی نموونە)
                      if (_can(AdminPerm.lab) && labStatus == LabStatus.managerReview && c['labSampleCode'] == null)
                        _actionButton(tr('پەسەندکردن و ناردن بۆ تاقیگە'), Icons.send, () => _sendToLab(c)),
                      if (_can(AdminPerm.lab) && labStatus == LabStatus.resultsReceived)
                        _actionButton(tr('پەسەندکردنی ئەنجامەکان'), Icons.fact_check, () => _run(() => FirebaseService.approveLabResults(widget.caseId), success: tr('ئەنجامەکان پەسەند کران ✓'))),
                      if (_can(AdminPerm.lab) && labStatus == LabStatus.resultApproved)
                        _actionButton(tr('بڵاوکردنەوە بۆ نەخۆش'), Icons.visibility, () => _run(
                              () => FirebaseService.releaseLabResults(caseId: widget.caseId, patientUid: (c['patientUid'] ?? '').toString()),
                              success: tr('ئەنجامەکان بۆ نەخۆش دەرکەوتن ✓'),
                            )),
                      if ((_isLab || _isStaff) && labStatus == LabStatus.approvedForLab && c['labStaffUid'] == myId)
                        _actionButton(tr('تۆمارکردنی ئەنجامەکان'), Icons.edit_note, () => _enterResults(c)),
                    ]),

                  // ---------------- کارەکانی بەڕێوەبەر
                  if (_can(AdminPerm.dispatch) || _can(AdminPerm.schedule) || (_can(AdminPerm.activeCare) && c['activeCare'] == true)) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (status != CaseStatus.assigned && (_can(AdminPerm.dispatch) || (_can(AdminPerm.schedule) && c['activeCare'] == true)))
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: _teal),
                            onPressed: () => _dispatch(c, visitCount),
                            icon: const Icon(Icons.send_rounded, color: Colors.white),
                            label: Text(visitCount == 0 ? tr('ناردن بۆ ستاف') : tr('ناردنی سەردانی داهاتوو'), style: const TextStyle(color: Colors.white)),
                          ),
                        if (status == CaseStatus.assigned && (_can(AdminPerm.dispatch) || _can(AdminPerm.schedule)))
                          OutlinedButton.icon(
                            onPressed: () => _confirm(
                              tr('هەڵوەشاندنەوەی سەردان'),
                              tr('سەردانی ئێستای {0} هەڵبوەشێنرێتەوە؟', [c['assignedStaffName']]),
                              Colors.orange,
                              () => FirebaseService.cancelVisit(caseId: widget.caseId, visitId: (c['currentVisitId'] ?? '').toString(), visitCount: visitCount),
                              tr('سەردانەکە هەڵوەشێنرایەوە'),
                            ),
                            icon: const Icon(Icons.undo, color: Colors.orange),
                            label: Text(tr('هەڵوەشاندنەوەی سەردان'), style: TextStyle(color: Colors.orange)),
                          ),
                        if ((status == CaseStatus.followUp || status == CaseStatus.newCase)
                            && (c['activeCare'] == true ? _can(AdminPerm.activeCare) : _can(AdminPerm.dispatch)))
                          OutlinedButton.icon(
                            onPressed: () => _confirm(
                              tr('داخستنی کۆتایی فایل'),
                              tr('ئەم فایلە وەک تەواوبوو دابخرێت؟ فایلەکە بۆ نەخۆش و بەڕێوەبەر دەمێنێتەوە.'),
                              Colors.green,
                              () => FirebaseService.closeCase(widget.caseId, activeCare: c['activeCare'] == true, hasDoctor: (c['careDoctorAccessUid'] ?? '').toString().isNotEmpty),
                              tr('فایلەکە داخرا ✓'),
                            ),
                            icon: const Icon(Icons.task_alt, color: Colors.green),
                            label: Text(tr('داخستنی کۆتایی'), style: TextStyle(color: Colors.green)),
                          ),
                      ],
                    ),
                    if (status == CaseStatus.assigned && response == VisitResponse.pending)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          minutesLeft > 0 ? tr('چاوەڕێی وەڵامی ستاف: {0} خولەک ماوە', [minutesLeft]) : tr('کاتی وەڵامدانەوە تەواو بوو'),
                          style: const TextStyle(color: Colors.orange),
                        ),
                      ),
                  ],

                  // ---------------- کاری ستاف
                  if (iAmAssigned && cv != null) ...[
                    const SizedBox(height: 6),
                    if (response == VisitResponse.pending && minutesLeft > 0) ...[
                      Text(tr('⏱ {0} خولەکت ماوە بۆ وەڵامدانەوە', [minutesLeft]), style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size(0, 48)),
                              onPressed: () => _accept(c, visitCount),
                              icon: const Icon(Icons.check, color: Colors.white),
                              label: Text(tr('قبوڵکردن'), style: TextStyle(color: Colors.white)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                              onPressed: () => _reject(c, visitCount),
                              icon: const Icon(Icons.close, color: Colors.red),
                              label: Text(tr('ڕەتکردنەوە'), style: TextStyle(color: Colors.red)),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (response == VisitResponse.pending && minutesLeft <= 0)
                      Text(tr('کاتی وەڵامدانەوە (٢٠ خولەک) تەواو بوو. ئەم داواکارییە بە خۆکار ڕەتکرایەوە.'),
                          style: TextStyle(color: Colors.red)),
                    if (accepted)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 50)),
                        onPressed: () async {
                          if (cv['stage'] == VisitStage.accepted) {
                            await _run(() => FirebaseService.startVisit(widget.caseId, currentVisit!.id));
                          }
                          if (!mounted) return;
                          final closed = await Navigator.push<bool>(
                            this.context,
                            MaterialPageRoute(
                              builder: (_) => VisitWorkScreen(
                                caseId: widget.caseId,
                                visitId: currentVisit!.id,
                                caseData: c,
                                staff: widget.staffAccount,
                              ),
                            ),
                          );
                          if (closed == true && mounted) Navigator.pop(this.context);
                        },
                        icon: const Icon(Icons.assignment, color: Colors.white),
                        label: Text(
                          cv['stage'] == VisitStage.accepted ? tr('کردنەوەی فایل و دەستپێکردنی سەردان') : tr('بەردەوامبوون لە سەردان'),
                          style: const TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      ),
                  ],

                  const SizedBox(height: 16),
                  if (!_isLab && visitsStream != null) ...[
                    Text(AppLocalization.get('visits_label'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (!vs.hasData)
                      const Center(child: CircularProgressIndicator(color: _teal))
                    else if (shownVisits.isEmpty)
                      Text(AppLocalization.get('no_visits_yet'), style: const TextStyle(color: Colors.grey))
                    else
                      Column(children: [for (final v in shownVisits.reversed) _visitCard(v.data(), visitId: v.id)]),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _actionButton(String label, IconData icon, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 44)),
          onPressed: onPressed,
          icon: Icon(icon, color: Colors.white),
          label: Text(label, style: const TextStyle(color: Colors.white)),
        ),
      );
}

// لیستی پشکنینەکان لەگەڵ نرخ (تەنها بۆ ئەوانەی ڕێگەیان پێدراوە)
class _LabPricesList extends StatelessWidget {
  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  final List<String> testNames;
  final List<String> testIds;

  const _LabPricesList({required this.stream, required this.testNames, required this.testIds});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        final prices = <String, num>{
          if (snap.hasData)
            for (final d in snap.data!.docs) d.id: (d.data()['price'] as num?) ?? 0,
        };
        num total = 0;
        final rows = <Widget>[];
        for (var i = 0; i < testNames.length; i++) {
          final id = i < testIds.length ? testIds[i] : '';
          final price = prices[id];
          if (price != null) total += price;
          rows.add(Row(
            children: [
              Expanded(child: Text('• ${testNames[i]}')),
              Text(price == null ? '-' : tr('{0} د', [price.toStringAsFixed(0)]), style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ));
        }
        return Column(
          children: [
            ...rows,
            const Divider(),
            Row(
              children: [
                Expanded(child: Text(tr('کۆی گشتی'), style: TextStyle(fontWeight: FontWeight.bold))),
                Text(tr('{0} دینار', [total.toStringAsFixed(0)]), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
              ],
            ),
          ],
        );
      },
    );
  }
}
