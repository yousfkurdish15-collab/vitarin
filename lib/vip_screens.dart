// vip_screens.dart
// پەڕەکانی پەرستاری چاودێری VIP (بڕوانە vip_service.dart بۆ یاساکان)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_service.dart';
import 'app_store.dart';
import 'care_service.dart';
import 'case_detail_screen.dart';
import 'catalog.dart';
import 'firebase_service.dart';
import 'live_query.dart';
import 'location_helper.dart';
import 'patient_extras.dart';
import 'tr.dart';
import 'ui_theme.dart';
import 'vip_service.dart';

const Color _gold = Color(0xFFB8860B);
const Color _goldSoft = Color(0xFFFBF3DC);
const String kVipPerm = 'canVip';

String _m(num v) => tr('{0} د', [v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')]);
String _hh(int h) => '${h.toString().padLeft(2, '0')}:00';
String _dt(dynamic t) => AppStore.formatTimestamp(t);

void _snack(BuildContext context, String text, [Color color = VC.green]) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));

Future<void> _run(BuildContext context, Future<void> Function() f, {String? ok}) async {
  try {
    await f();
    if (ok != null && context.mounted) _snack(context, ok);
  } catch (e) {
    if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
  }
}

String _dayName(DateTime d) {
  final diff = VipService.dayOnly(d).difference(VipService.dayOnly(DateTime.now())).inDays;
  if (diff == 0) return tr('ئەمڕۆ');
  if (diff == 1) return tr('سبەی');
  return tr(const ['دووشەممە', 'سێشەممە', 'چوارشەممە', 'پێنجشەممە', 'هەینی', 'شەممە', 'یەکشەممە'][d.weekday - 1]);
}

// ================================================================ هەڵبژاردنەکان (هاوبەش)
class _DayRow extends StatelessWidget {
  final DateTime? value;
  final int count;
  final ValueChanged<DateTime> onChanged;
  const _DayRow({required this.value, required this.onChanged, this.count = 14});

  @override
  Widget build(BuildContext context) {
    final today = VipService.dayOnly(DateTime.now());
    final days = [for (var i = 0; i < count; i++) today.add(Duration(days: i))];
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final d = days[i];
          final on = value != null && VipService.dayOnly(value!) == d;
          return GestureDetector(
            onTap: () => onChanged(d),
            child: Container(
              width: 72,
              decoration: BoxDecoration(color: on ? _gold : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? _gold : VC.line)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(_dayName(d), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: on ? Colors.white : VC.slate)),
                Text('${d.day}/${d.month}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: on ? Colors.white : VC.ink)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

// ٦ تا ٢٤ کاتژمێر، ١٢ و ٢٤ ئەستوور (وەک دوگمەی ئەکتیڤ بوون)
class _HoursChips extends StatelessWidget {
  final int? value;
  final ValueChanged<int> onChanged;
  const _HoursChips({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (var h = VipService.minHours; h <= 24; h++)
          ChoiceChip(
            label: Text('$h', style: TextStyle(fontWeight: (h == 12 || h == 24) ? FontWeight.w900 : FontWeight.w600, fontSize: (h == 12 || h == 24) ? 15 : 13, color: value == h ? Colors.white : VC.ink)),
            selected: value == h,
            showCheckmark: false,
            selectedColor: _gold,
            side: (h == 12 || h == 24) ? const BorderSide(color: _gold, width: 1.5) : null,
            onSelected: (_) => onChanged(h),
          ),
      ]);
}

class _StartHourChips extends StatelessWidget {
  final DateTime? day;
  final int? value;
  final ValueChanged<int> onChanged;
  const _StartHourChips({required this.day, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (day == null) return Text(tr('سەرەتا ڕۆژێک هەڵبژێرە'), style: const TextStyle(color: VC.muted));
    final now = DateTime.now();
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (var h = 0; h < 24; h++)
        if (VipService.dayOnly(day!).add(Duration(hours: h)).isAfter(now.add(const Duration(minutes: 59))))
          ChoiceChip(
            label: Text(_hh(h), textDirection: TextDirection.ltr, style: TextStyle(color: value == h ? Colors.white : VC.ink, fontWeight: FontWeight.w700)),
            selected: value == h,
            showCheckmark: false,
            selectedColor: _gold,
            onSelected: (_) => onChanged(h),
          ),
    ]);
  }
}

class _DaysStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _DaysStepper({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton.filledTonal(onPressed: value > 1 ? () => onChanged(value - 1) : null, icon: const Icon(Icons.remove)),
        Expanded(
          child: Text(tr('{0} ڕۆژ', [value]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _gold)),
        ),
        IconButton.filledTonal(onPressed: value < VipService.maxDays ? () => onChanged(value + 1) : null, icon: const Icon(Icons.add)),
      ]);
}

Widget _label(IconData i, String t) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(children: [sIcon(i, _gold, 22), const SizedBox(width: 6), Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800)))]),
    );

// ================================================================ داواکاری نەخۆش
class VipDraft {
  DateTime? start;
  int days = 1;
  int? hours = 12;
  int? startHour;
  final note = TextEditingController();

  String? error() {
    if (start == null) return tr('تکایە ڕۆژی دەستپێکردن هەڵبژێرە');
    if (days == 1) {
      if (hours == null) return tr('تکایە ژمارەی کاتژمێرەکان هەڵبژێرە');
      if (startHour == null) return tr('تکایە کاتژمێری دەستپێکردن هەڵبژێرە');
      final from = VipService.dayOnly(start!).add(Duration(hours: startHour!));
      if (!from.isAfter(DateTime.now().add(const Duration(minutes: 59)))) return tr('کاتی دەستپێکردن لانیکەم یەک کاتژمێر دوای ئێستا دەبێت');
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
        'startDay': Timestamp.fromDate(VipService.dayOnly(start!)),
        'days': days,
        if (days == 1) 'hours': hours,
        if (days == 1) 'startHour': startHour,
        if (days > 1) 'daily': 'day',
        'note': note.text.trim(),
      };

  void reset() {
    start = null;
    days = 1;
    hours = 12;
    startHour = null;
    note.clear();
  }
}

class VipRequestFields extends StatelessWidget {
  final VipDraft draft;
  final VoidCallback onChanged;
  const VipRequestFields({super.key, required this.draft, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final d = draft;
    return Card(
      color: _goldSoft,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _gold, width: 1.2)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            sIcon(Icons.workspace_premium, _gold, 30),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('پەرستاری چاودێری VIP'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _gold))),
          ]),
          const SizedBox(height: 4),
          Text(tr('پەرستارێک لە ماڵەکەتان دەمێنێتەوە و بە بەردەوامی چاودێری نەخۆشەکەتان دەکات.'), style: const TextStyle(color: VC.slate)),
          _label(Icons.calendar_month, tr('١. ڕۆژی دەستپێکردن')),
          _DayRow(value: d.start, onChanged: (v) {
            d.start = v;
            d.startHour = null;
            onChanged();
          }),
          _label(Icons.date_range, tr('٢. چەند ڕۆژ؟ (١ تا ٣٠)')),
          _DaysStepper(value: d.days, onChanged: (v) {
            d.days = v;
            onChanged();
          }),
          if (d.days == 1) ...[
            _label(Icons.timelapse, tr('٣. چەند کاتژمێر؟ (٦ تا ٢٤)')),
            _HoursChips(value: d.hours, onChanged: (v) {
              d.hours = v;
              onChanged();
            }),
            _label(Icons.schedule, tr('کاتژمێری دەستپێکردن')),
            _StartHourChips(day: d.start, value: d.startHour, onChanged: (v) {
              d.startHour = v;
              onChanged();
            }),
            const SizedBox(height: 6),
            Text(tr('ئەگەر زیاتر لە ٢٤ کاتژمێرت پێویستە، ژمارەی ڕۆژەکان زیاد بکە.'), style: const TextStyle(fontSize: 12, color: VC.muted)),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(tr('هەر ڕۆژێک شەفتێکی ١٢ کاتژمێری (٨ بۆ ٨). پەرستاری یەکەم لەگەڵتان دیاری دەکات ڕۆژ بێت یان شەو، یان ٢٤ کاتژمێر.'),
                  style: const TextStyle(fontSize: 12.5, color: VC.slate)),
            ),
          _label(Icons.edit_note, tr('تێبینی')),
          TextField(
            controller: d.note,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: tr('بۆ نموونە: نازانم چەند ڕۆژم پێویستە، یان باری نەخۆشەکە ...'),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ]),
      ),
    );
  }
}

String vipRequestSummary(Map<String, dynamic> r) => [
      if (VipService.ts(r['startDay']) != null) tr('لە {0}', [AppStore.formatDate(VipService.dayOnly(VipService.ts(r['startDay'])!)).split(' ').first]),
      if (VipService.isHourly(r))
        tr('١ ڕۆژ · {0} کاتژمێر لە {1}', [(r['hours'] as num).toInt(), _hh(((r['startHour'] as num?) ?? 0).toInt())])
      else
        tr('{0} ڕۆژ', [((r['days'] as num?) ?? 1).toInt()]),
      if (!VipService.isHourly(r) && r['daily'] != null) tr(VipService.dailyLabel(r['daily'].toString())),
    ].join(' · ');

// ================================================================ هەڵبژاردنی پەرستار و ناردنی شەفت
Future<List<UserAccount>> _nurses() async {
  final q = await FirebaseService.users.where('role', isEqualTo: 'staff').get();
  return q.docs
      .map((d) => UserAccount.fromMap(d.id, d.data()))
      .where((u) => u.status == 'approved' && !u.blocked && !u.deleted && !{Catalog.roleAdmin, Catalog.roleLab, CareService.roleSpecialist}.contains(u.staffRole))
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));
}

// کاتی تایبەت (بۆ ڕۆژی یەکەم پێش پلان، یان هەر کاتێک)
Future<void> vipDispatchDialog(BuildContext context, String caseId, Map<String, dynamic> c, {List<(DateTime, DateTime)> slots = const []}) async {
  final nurses = await _nurses();
  if (!context.mounted) return;
  UserAccount? staff;
  final picked = <int>{if (slots.isNotEmpty) 0};
  final req = VipService.effectivePlan(c);
  final reqStart = VipService.ts(req['startDay']);
  DateTime? day = reqStart != null && !VipService.dayOnly(reqStart).isBefore(VipService.dayOnly(DateTime.now())) ? VipService.dayOnly(reqStart) : VipService.dayOnly(DateTime.now());
  int? startHour = VipService.isHourly(req) ? ((req['startHour'] as num?) ?? VipService.shiftHour).toInt() : VipService.shiftHour;
  int? hours = VipService.isHourly(req) ? (req['hours'] as num).toInt() : 12;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (context, setD) => AlertDialog(
        title: Text(tr('ناردنی پەرستار (VIP)')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: staff?.uid,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('پەرستار'), border: const OutlineInputBorder()),
                items: [for (final n in nurses) DropdownMenuItem(value: n.uid, child: Text('${n.name} · ${Catalog.nameOf(Catalog.staffRoles, n.staffRole)}', overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setD(() => staff = nurses.firstWhere((n) => n.uid == v)),
              ),
              if (slots.isNotEmpty) ...[
                _label(Icons.event_available, tr('کاتەکان (دەتوانیت ٢ × ١٢ هەڵبژێریت بۆ ٢٤ کاتژمێر)')),
                for (final (i, s) in slots.indexed)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: _gold,
                    value: picked.contains(i),
                    title: Text('${AppStore.formatDate(s.$1)} ← ${_hh(s.$2.hour)}', textDirection: TextDirection.rtl),
                    onChanged: (v) => setD(() => v == true ? picked.add(i) : picked.remove(i)),
                  ),
              ] else ...[
                _label(Icons.calendar_month, tr('ڕۆژ')),
                _DayRow(value: day, count: 31, onChanged: (v) => setD(() => day = v)),
                _label(Icons.schedule, tr('کاتژمێری دەستپێکردن')),
                Wrap(spacing: 4, runSpacing: 4, children: [
                  for (var h = 0; h < 24; h++)
                    ChoiceChip(
                      label: Text(_hh(h), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, color: startHour == h ? Colors.white : VC.ink, fontWeight: h == 8 || h == 20 ? FontWeight.w900 : FontWeight.w600)),
                      selected: startHour == h,
                      showCheckmark: false,
                      selectedColor: _gold,
                      onSelected: (_) => setD(() => startHour = h),
                    ),
                ]),
                _label(Icons.timelapse, tr('چەند کاتژمێر')),
                _HoursChips(value: hours, onChanged: (v) => setD(() => hours = v)),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _gold),
            onPressed: () {
              if (staff == null || (slots.isNotEmpty ? picked.isEmpty : (day == null || startHour == null || hours == null))) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تکایە پەرستار و کات هەڵبژێرە'))));
                return;
              }
              Navigator.pop(dc, true);
            },
            child: Text(tr('ناردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
  if (ok != true || staff == null || !context.mounted) return;
  await _run(context, () async {
    if (slots.isNotEmpty) {
      // کاتە یەک لە دوای یەکەکان دەبنە یەک شەفت (بۆ نموونە ٢ × ١٢ = ٢٤)
      final chosen = picked.toList()..sort();
      var groups = <List<(DateTime, DateTime)>>[];
      for (final i in chosen) {
        final s = slots[i];
        if (groups.isNotEmpty && groups.last.last.$2 == s.$1) {
          groups.last.add(s);
        } else {
          groups.add([s]);
        }
      }
      for (final g in groups) {
        await VipService.dispatch(caseId: caseId, c: c, staff: staff!, from: g.first.$1, to: g.last.$2, slotKeys: [for (final s in g) CareService.slotKey(s.$1)]);
      }
    } else {
      final from = day!.add(Duration(hours: startHour!));
      await VipService.dispatch(caseId: caseId, c: c, staff: staff!, from: from, to: from.add(Duration(hours: hours!)));
    }
  }, ok: tr('نێردرا ✓'));
}

// ================================================================ پلانی پەرستاری یەکەم
Future<void> vipPlanDialog(BuildContext context, String caseId, Map<String, dynamic> c, String byName) async {
  final req = VipService.mapOf(c['vipRequest']);
  final old = VipService.mapOf(c['vipPlan']);
  final base = old.isNotEmpty ? old : req;
  DateTime? start = VipService.ts(base['startDay']) ?? VipService.dayOnly(DateTime.now());
  var days = ((base['days'] as num?) ?? 1).toInt();
  int? hours = (base['hours'] as num?)?.toInt() ?? 12;
  int? startHour = (base['startHour'] as num?)?.toInt() ?? VipService.shiftHour;
  var daily = (base['daily'] ?? 'day').toString();
  final needs = TextEditingController(text: (old['needs'] ?? '').toString());
  final note = TextEditingController(text: (old['note'] ?? '').toString());
  final ok = await showDialog<bool>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (context, setD) => AlertDialog(
        title: Text(tr('پلانی چاودێری VIP')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(tr('لەگەڵ خێزانی نەخۆش دیاری بکە یان دڵنیای بکەرەوە. بەڕێوەبەر پەسەندی دەکات.'), style: const TextStyle(color: VC.muted, fontSize: 12.5)),
              _label(Icons.calendar_month, tr('ڕۆژی دەستپێکردن')),
              _DayRow(value: start, count: 31, onChanged: (v) => setD(() => start = v)),
              _label(Icons.date_range, tr('چەند ڕۆژ')),
              _DaysStepper(value: days, onChanged: (v) => setD(() => days = v)),
              if (days == 1) ...[
                _label(Icons.schedule, tr('کاتژمێری دەستپێکردن')),
                Wrap(spacing: 4, runSpacing: 4, children: [
                  for (var h = 0; h < 24; h++)
                    ChoiceChip(
                      label: Text(_hh(h), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, color: startHour == h ? Colors.white : VC.ink)),
                      selected: startHour == h,
                      showCheckmark: false,
                      selectedColor: _gold,
                      onSelected: (_) => setD(() => startHour = h),
                    ),
                ]),
                _label(Icons.timelapse, tr('چەند کاتژمێر')),
                _HoursChips(value: hours, onChanged: (v) => setD(() => hours = v)),
              ] else ...[
                _label(Icons.wb_twilight, tr('هەر ڕۆژێک')),
                for (final k in ['day', 'night', 'full'])
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: _gold,
                    value: k,
                    groupValue: daily,
                    title: Text(tr(VipService.dailyLabel(k)), style: TextStyle(fontWeight: k == 'full' ? FontWeight.w900 : FontWeight.w600)),
                    onChanged: (v) => setD(() => daily = v ?? 'day'),
                  ),
              ],
              _label(Icons.medical_services, tr('چی پێویستە؟')),
              TextField(controller: needs, maxLines: 3, decoration: InputDecoration(hintText: tr('بۆ نموونە: گۆڕینی جێگا، دەرمان لە کاتی خۆی، پێوانە ...'), border: const OutlineInputBorder())),
              _label(Icons.edit_note, tr('تێبینی من')),
              TextField(controller: note, maxLines: 3, decoration: const InputDecoration(border: OutlineInputBorder())),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _gold),
            onPressed: () => Navigator.pop(dc, start != null),
            child: Text(tr('ناردن بۆ ڕەزامەندی'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  await _run(
      context,
      () => VipService.submitPlan(caseId, c, {
            'startDay': Timestamp.fromDate(VipService.dayOnly(start!)),
            'days': days,
            if (days == 1) 'hours': hours,
            if (days == 1) 'startHour': startHour,
            if (days > 1) 'daily': daily,
            'needs': needs.text.trim(),
            'note': note.text.trim(),
          }, byName),
      ok: tr('نێردرا بۆ ڕەزامەندی ✓'));
}

// ================================================================ فایلی VIP (هەموو بینەرەکان)
class VipCaseView extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final CaseViewer viewer;
  final UserAccount? staffAccount;
  const VipCaseView({super.key, required this.caseId, required this.c, required this.viewer, this.staffAccount});

  bool get _manager => viewer == CaseViewer.manager;
  bool get _realManager => _manager && !AdminMode.isAdmin;
  bool get _canManage => _manager && AdminMode.can(kVipPerm);
  bool get _patient => viewer == CaseViewer.patient;
  bool get _staff => viewer == CaseViewer.staff;

  @override
  Widget build(BuildContext context) {
    final status = (c['status'] ?? CaseStatus.newCase).toString();
    final closed = status == CaseStatus.closed;
    final req = VipService.mapOf(c['vipRequest']);
    final plan = VipService.mapOf(c['vipPlan']);
    final now = VipService.mapOf(c['vipNow']);
    final diseases = ((c['chronicDiseases'] as List?) ?? const []).map((e) => Catalog.nameOf(Catalog.diseases, e.toString())).join(tr('، '));
    final phone = (c['phone'] ?? '').toString();
    final location = (c['location'] ?? '').toString();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: _goldSoft,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                sIcon(Icons.workspace_premium, _gold, 28),
                const SizedBox(width: 6),
                Expanded(child: Text(tr('پەرستاری چاودێری VIP'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _gold))),
                caseStatusChip(status),
              ]),
              const Divider(),
              Text('👤 ${c['patientName'] ?? ''}${(c['age'] ?? '').toString().isNotEmpty ? ' · ${tr('تەمەن: {0}', [c['age']])}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if ((c['accountName'] ?? '').toString().isNotEmpty) Text(tr('داواکار: {0}', [c['accountName']])),
              if (diseases.isNotEmpty && !_patient) Text(tr('نەخۆشی درێژخایەن: {0}', [diseases])),
              if (phone.isNotEmpty && !_patient)
                Row(children: [
                  Text('📞 $phone', textDirection: TextDirection.ltr),
                  const Spacer(),
                  if (_manager)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: VC.green),
                      onPressed: () => launchUrl(Uri.parse('tel:$phone')),
                      icon: const Icon(Icons.call, size: 18),
                      label: Text(tr('پەیوەندی')),
                    ),
                ]),
              if (location.isNotEmpty && !_patient) ...[
                const SizedBox(height: 4),
                Text('📍 ${location.replaceAll('\n', ' · ')}'),
                OpenMapButton(location),
              ],
            ]),
          ),
        ),
        if (!_patient) AllergyBanner(c['allergies']),
        _card(Icons.assignment, tr('داواکاری نەخۆش'), [
          Text(vipRequestSummary(req), style: const TextStyle(fontWeight: FontWeight.bold)),
          if ((req['note'] ?? '').toString().isNotEmpty) Text('📝 ${req['note']}'),
          Text(tr('نێردرا: {0}', [_dt(c['createdAt'])]), style: const TextStyle(color: VC.muted, fontSize: 12)),
        ]),
        if (now.isNotEmpty)
          Card(
            color: VC.greenSoft,
            child: ListTile(
              leading: vIcon(Icons.person_pin_circle, VC.green),
              title: Text(tr('لە ئێستادا لەگەڵ نەخۆشەکەیە:'), style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(now.values.map((v) => '${VipService.mapOf(v)['name'] ?? ''} (${tr('لە {0}', [_dt(VipService.mapOf(v)['since'])])})').join('\n')),
            ),
          ),
        _planCard(context, plan),
        if (_patient && status == CaseStatus.newCase && (c['assignedStaffUid'] ?? '') == '')
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: VC.red),
            onPressed: () => _run(context, () => FirebaseService.cancelMyRequest(caseId, (c['patientName'] ?? '').toString()), ok: tr('داواکارییەکە هەڵوەشێنرایەوە')),
            icon: const Icon(Icons.cancel),
            label: Text(tr('هەڵوەشاندنەوەی داواکاری')),
          ),
        if (_realManager) VipPricingCard(caseId: caseId, c: c),
        if (_canManage) _ShiftsSection(caseId: caseId, c: c, closed: closed),
        if (!_patient) _NotesList(caseId: caseId),
        if (_canManage && !closed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dc) => AlertDialog(
                    title: Text(tr('داخستنی فایلی VIP؟')),
                    content: Text(tr('دوای داخستن هیچ شەفتێکی تر نانێردرێت.')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
                      ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('داخستن'))),
                    ],
                  ),
                );
                if (ok == true && context.mounted) await _run(context, () => VipService.closeCase(caseId, c), ok: tr('فایلەکە داخرا ✓'));
              },
              icon: const Icon(Icons.lock),
              label: Text(tr('داخستنی فایل')),
            ),
          ),
        if (_staff && staffAccount != null) VipShiftsBanner(account: staffAccount!, caseId: caseId),
      ],
    );
  }

  Widget _planCard(BuildContext context, Map<String, dynamic> plan) {
    if (plan.isEmpty) {
      return _card(Icons.event_note, tr('پلان'), [
        Text(_patient ? tr('دوای هاتنی پەرستاری یەکەم، پلانەکە لەگەڵتان دیاری دەکرێت.') : tr('پەرستاری یەکەم لە ماڵی نەخۆش پلانەکە دەنووسێت.'), style: const TextStyle(color: VC.muted)),
      ]);
    }
    final approved = plan['status'] == 'approved';
    return _card(Icons.event_note, approved ? tr('پلانی پەسەندکراو ✓') : tr('پلان (چاوەڕێی ڕەزامەندی)'), [
      Text(vipRequestSummary(plan), style: const TextStyle(fontWeight: FontWeight.bold)),
      if (!_patient && (plan['needs'] ?? '').toString().isNotEmpty) Text(tr('پێویستییەکان: {0}', [plan['needs']])),
      if (!_patient && (plan['note'] ?? '').toString().isNotEmpty) Text('📝 ${plan['note']}'),
      if (!_patient) Text(tr('نووسەر: {0} · {1}', [plan['byName'] ?? '', _dt(plan['at'])]), style: const TextStyle(color: VC.muted, fontSize: 12)),
      if (!approved && _canManage)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: VC.green),
            onPressed: () => _run(context, () => VipService.approvePlan(caseId, c), ok: tr('پلان پەسەند کرا ✓ کاتەکان لە خشتەی ڕۆژانەدا دەردەکەون.')),
            icon: const Icon(Icons.check, color: Colors.white),
            label: Text(tr('ڕەزامەندی'), style: const TextStyle(color: Colors.white)),
          ),
        ),
    ]);
  }
}

Widget _card(IconData icon, String title, List<Widget> children, {Color color = _gold}) => Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [sIcon(icon, color, 22), const SizedBox(width: 6), Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: color)))]),
          const SizedBox(height: 6),
          ...children,
        ]),
      ),
    );

String _shiftStatus(String s) => switch (s) {
      VipShift.sent => tr('نێردرا (چاوەڕێی وەڵام)'),
      VipShift.accepted => tr('قبوڵ کرا'),
      VipShift.rejected => tr('ڕەت کرایەوە'),
      VipShift.arrived => tr('لە ماڵی نەخۆشە'),
      VipShift.left => tr('تەواو بوو'),
      VipShift.cancelled => tr('هەڵوەشێنرایەوە'),
      _ => s,
    };

Color _shiftColor(String s) => switch (s) {
      VipShift.sent => VC.orange,
      VipShift.accepted => VC.blue,
      VipShift.rejected || VipShift.cancelled => VC.red,
      VipShift.arrived => VC.green,
      _ => VC.slate,
    };

// بەڕێوەبەر/ئادمین: شەفتەکان، کاتە نەنێردراوەکان، ناردن
class _ShiftsSection extends StatelessWidget {
  final String caseId;
  final Map<String, dynamic> c;
  final bool closed;
  const _ShiftsSection({required this.caseId, required this.c, required this.closed});

  @override
  Widget build(BuildContext context) {
    final pending = VipService.pendingSlots(c);
    return LiveQuery(
      create: () => VipService.streamShiftsOf(caseId),
      builder: (context, snap) {
        final list = [for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {...d.data(), 'id': d.id}]
          ..sort((a, b) => (VipService.ts(b['from']) ?? DateTime(0)).compareTo(VipService.ts(a['from']) ?? DateTime(0)));
        return _card(Icons.badge, tr('شەفتەکان'), [
          if (!closed && pending.isNotEmpty) ...[
            Text(tr('کاتە نەنێردراوەکان (٤٨ کاتژمێری داهاتوو):'), style: const TextStyle(fontWeight: FontWeight.bold, color: VC.orange)),
            for (final s in pending)
              Row(children: [
                Expanded(child: Text('⏰ ${AppStore.formatDate(s.$1)} ← ${_hh(s.$2.hour)}')),
                IconButton(tooltip: tr('پێویست ناکات'), icon: const Icon(Icons.close, color: VC.muted), onPressed: () => _run(context, () => VipService.skipSlot(caseId, s.$1))),
              ]),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _gold),
              onPressed: () => vipDispatchDialog(context, caseId, c, slots: pending),
              icon: const Icon(Icons.send, color: Colors.white),
              label: Text(tr('ناردنی پەرستار بۆ ئەم کاتانە'), style: const TextStyle(color: Colors.white)),
            ),
            const Divider(),
          ],
          if (!closed)
            OutlinedButton.icon(
              onPressed: () => vipDispatchDialog(context, caseId, c),
              icon: const Icon(Icons.person_add_alt_1, color: _gold),
              label: Text(list.isEmpty ? tr('ناردنی پەرستاری یەکەم') : tr('ناردنی پەرستار (کاتی تایبەت)')),
            ),
          if (list.isEmpty) Text(tr('هێشتا هیچ شەفتێک نەنێردراوە.'), style: const TextStyle(color: VC.muted)),
          for (final s in list)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.circle, size: 14, color: _shiftColor((s['status'] ?? '').toString())),
              title: Text('${s['staffName'] ?? ''} · ${_shiftStatus((s['status'] ?? '').toString())}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text([
                '${_dt(s['from'])} ← ${_dt(s['to'])}',
                if (s['arrivedAt'] != null) tr('گەیشت: {0}{1}', [_dt(s['arrivedAt']), s['arriveGps'] == false ? tr(' (بێ GPS)') : '']),
                if (s['leftAt'] != null) tr('ڕۆیشت: {0} · {1} کاتژمێر', [_dt(s['leftAt']), s['hours'] ?? 0]),
              ].join('\n')),
              trailing: closed
                  ? null
                  : s['status'] == VipShift.rejected
                      ? IconButton(tooltip: tr('ناردن بۆ کەسێکی تر'), icon: const Icon(Icons.refresh, color: _gold), onPressed: () async {
                          await VipService.cancelShift(s);
                          if (context.mounted) await vipDispatchDialog(context, caseId, c);
                        })
                      : (s['status'] == VipShift.sent || s['status'] == VipShift.accepted)
                          ? IconButton(tooltip: tr('هەڵوەشاندنەوە'), icon: const Icon(Icons.cancel_outlined, color: VC.red), onPressed: () => _run(context, () => VipService.cancelShift(s)))
                          : null,
            ),
        ]);
      },
    );
  }
}

// تێبینی و پێوانەکانی شەفتەکان (پەرستاری دواتر دەیانبینێت)
class _NotesList extends StatelessWidget {
  final String caseId;
  const _NotesList({required this.caseId});

  @override
  Widget build(BuildContext context) => LiveQuery(
        create: () => VipService.streamNotes(caseId),
        builder: (context, snap) {
          if (snap.hasError) return const SizedBox.shrink();
          final docs = snap.data?.docs ?? const [];
          return _card(Icons.fact_check, tr('تێبینی و ڕاپۆرتی شەفتەکان'), [
            if (docs.isEmpty) Text(tr('هێشتا هیچ تێبینییەک نییە.'), style: const TextStyle(color: VC.muted)),
            for (final d in docs) _noteTile(d.data()),
          ], color: VC.teal);
        },
      );
}

Widget _noteTile(Map<String, dynamic> n) {
  final report = n['kind'] == 'report';
  final v = VipService.mapOf(n['vitals']).map((k, v) => MapEntry(k, v.toString()));
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: report ? VC.blueSoft : VC.bg, borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${report ? tr('📋 ڕاپۆرتی کۆتایی شەفت') : '🕒'} · ${n['byName'] ?? ''} · ${_dt(n['at'])}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
      if (v.isNotEmpty) VitalsText(v),
      if ((n['meds'] ?? '').toString().isNotEmpty) Text('💊 ${n['meds']}'),
      if ((n['text'] ?? '').toString().isNotEmpty) Text((n['text']).toString()),
    ]),
  );
}

// ================================================================ بەڕێوەبەر: نرخ و ٪ (نەخۆش و ئادمین نایبینن)
class VipPricingCard extends StatefulWidget {
  final String caseId;
  final Map<String, dynamic> c;
  const VipPricingCard({super.key, required this.caseId, required this.c});

  @override
  State<VipPricingCard> createState() => _VipPricingCardState();
}

class _VipPricingCardState extends State<VipPricingCard> {
  late final _stream = VipService.billing.doc(widget.caseId).snapshots();
  final _rate = TextEditingController();
  final _pct = TextEditingController();
  String _mode = '';
  bool _loaded = false;

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          final b = snap.data?.data() ?? const <String, dynamic>{};
          if (!_loaded && snap.hasData) {
            _loaded = true;
            _mode = (b['mode'] ?? (VipService.isHourly(VipService.mapOf(widget.c['vipRequest'])) ? 'hour' : 'shift')).toString();
            if (b['rate'] != null) _rate.text = (b['rate'] as num).toStringAsFixed(0);
            if (b['nursePct'] != null) _pct.text = (b['nursePct'] as num).toString();
          }
          final pct = num.tryParse(AppStore.normalizeDigits(_pct.text)) ?? 0;
          final out = VipService.outstanding(b), outH = VipService.outstandingHours(b);
          return _card(Icons.payments, tr('نرخ و حساب (تەنها بەڕێوەبەر)'), [
            Text(tr('یەک نرخ بۆ هەموو شتێک (کرێی ڕێگاش). نەخۆش نرخ نابینێت.'), style: const TextStyle(color: VC.muted, fontSize: 12)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'hour', label: Text(tr('بە کاتژمێر'))),
                ButtonSegment(value: 'shift', label: Text(tr('بە ١٢ کاتژمێر'))),
              ],
              selected: {_mode.isEmpty ? 'shift' : _mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _rate,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: _mode == 'hour' ? tr('نرخی ١ کاتژمێر (دینار)') : tr('نرخی ١٢ کاتژمێر (دینار)'), border: const OutlineInputBorder(), isDense: true),
            ),
            if (_mode != 'hour') Text(tr('٢٤ کاتژمێر = ٢ × ئەم نرخە. کاتژمێری زیادە بە ڕێژە حیساب دەکرێت.'), style: const TextStyle(fontSize: 11.5, color: VC.muted)),
            const SizedBox(height: 8),
            TextField(
              controller: _pct,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr('٪ی پەرستار'), border: const OutlineInputBorder(), isDense: true),
            ),
            if (pct > 0 && pct <= 100)
              Text(tr('٪{0} بۆ پەرستار · ٪{1} بۆ ئەپەکە', [pct, 100 - pct]), style: const TextStyle(fontWeight: FontWeight.bold, color: _gold)),
            const SizedBox(height: 6),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _gold),
              onPressed: () {
                final rate = num.tryParse(AppStore.normalizeDigits(_rate.text.trim()));
                final p = num.tryParse(AppStore.normalizeDigits(_pct.text.trim()));
                if (rate == null || rate <= 0 || p == null || p < 0 || p > 100) {
                  _snack(context, tr('تکایە نرخ و ٪ بە دروستی بنووسە'), VC.red);
                  return;
                }
                _run(context, () => VipService.setPricing(widget.caseId, (widget.c['patientName'] ?? '').toString(), mode: _mode.isEmpty ? 'shift' : _mode, rate: rate, nursePct: p),
                    ok: tr('پاشەکەوت کرا ✓'));
              },
              child: Text(tr('پاشەکەوتکردن'), style: const TextStyle(color: Colors.white)),
            ),
            const Divider(),
            _kv(tr('کاتژمێری کارکراو'), '${(b['chargedHours'] as num?) ?? 0}'),
            _kv(tr('کۆی پارە'), _m((b['charged'] as num?) ?? 0)),
            _kv(tr('وەرگیراو (واسڵ)'), _m((b['received'] as num?) ?? 0)),
            _kv(tr('ماوە (قەرز)'), tr('{0} ({1} کاتژمێر)', [_m(out), outH]), color: out > 0 ? VC.red : VC.green),
          ]);
        },
      );
}

Widget _kv(String k, String v, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [Expanded(child: Text(k)), Text(v, style: TextStyle(fontWeight: FontWeight.bold, color: color))]),
    );

// ================================================================ ستاف: شەفتەکانم (لە داشبۆرد)
class VipShiftsBanner extends StatelessWidget {
  final UserAccount account;
  final String? caseId; // تەنها شەفتەکانی ئەم فایلە
  const VipShiftsBanner({super.key, required this.account, this.caseId});

  @override
  Widget build(BuildContext context) => LiveQuery(
        create: () => VipService.streamMyShifts(account.uid),
        builder: (context, snap) {
          final list = [
            for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
              if (VipShift.live.contains(d.data()['status']) && (caseId == null || d.data()['caseId'] == caseId)) {...d.data(), 'id': d.id}
          ]..sort((a, b) => (VipService.ts(a['from']) ?? DateTime(0)).compareTo(VipService.ts(b['from']) ?? DateTime(0)));
          if (list.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            child: Column(children: [
              for (final s in list)
                Card(
                  color: _goldSoft,
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: vIcon(Icons.workspace_premium, _gold),
                    title: Text(tr('⭐ VIP: {0}', [s['patientName'] ?? '']), style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${_dt(s['from'])} ← ${_dt(s['to'])}\n${_shiftStatus((s['status'] ?? '').toString())}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VipShiftScreen(shiftId: s['id'].toString(), account: account))),
                  ),
                ),
            ]),
          );
        },
      );
}

// ================================================================ ستاف: پەڕەی شەفت
class VipShiftScreen extends StatefulWidget {
  final String shiftId;
  final UserAccount account;
  const VipShiftScreen({super.key, required this.shiftId, required this.account});

  @override
  State<VipShiftScreen> createState() => _VipShiftScreenState();
}

class _VipShiftScreenState extends State<VipShiftScreen> {
  late final _shift = VipService.shifts.doc(widget.shiftId).snapshots();
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _case;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _bill;
  bool _busy = false;
  bool _released = false; // دوای ڕۆیشتن دەسەڵاتی فایل لادەبرێت

  Future<void> _do(Future<void> Function() f, {String? ok}) async {
    setState(() => _busy = true);
    await _run(context, f, ok: ok);
    if (mounted) setState(() => _busy = false);
  }

  Future<(double?, double?)> _gps() async {
    final p = await getCurrentPositionOrShowError(context);
    return (p?.latitude, p?.longitude);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: VC.bg,
        appBar: VAppBar(title: Text(tr('شەفتی VIP')), centerTitle: true),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _shift,
          builder: (context, ss) {
            if (ss.hasError) return Center(child: Text(tr('هەڵە: {0}', [ss.error])));
            if (!ss.hasData) return const Center(child: CircularProgressIndicator(color: _gold));
            final s = {...?ss.data!.data(), 'id': widget.shiftId};
            final status = (s['status'] ?? '').toString();
            final from = VipService.ts(s['from']);
            final opens = from?.subtract(const Duration(hours: FirebaseService.staffOpenHoursBefore));
            final open = opens == null || !DateTime.now().isBefore(opens);
            final caseId = (s['caseId'] ?? '').toString();
            if (open && (status == VipShift.accepted || status == VipShift.arrived || status == VipShift.sent)) {
              _case ??= FirebaseService.streamCase(caseId);
              _bill ??= VipService.billing.doc(caseId).snapshots();
            }
            return Stack(children: [
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _case,
                builder: (context, cs) {
                  final c = cs.data?.data();
                  if (status == VipShift.left && c != null && !_released && !_busy) {
                    _released = true;
                    VipService.release(s);
                  }
                  return ListView(padding: const EdgeInsets.all(14), children: [
                    Card(
                      color: _goldSoft,
                      child: ListTile(
                        leading: vIcon(Icons.workspace_premium, _gold),
                        title: Text('${s['patientName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                        subtitle: Text('${_dt(s['from'])} ← ${_dt(s['to'])}\n${_shiftStatus(status)}'),
                        isThreeLine: true,
                      ),
                    ),
                    if (!open && status != VipShift.left)
                      Card(child: ListTile(leading: vIcon(Icons.lock_clock, VC.orange), title: Text(tr('فایلی نەخۆش {0} دەکرێتەوە (٢ کاتژمێر پێش شەفت).', [AppStore.formatDate(opens)])))),
                    if (status == VipShift.sent)
                      Row(children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: VC.green, padding: const EdgeInsets.all(14)),
                            onPressed: _busy ? null : () => _do(() => VipService.respond(s, true, widget.account.name), ok: tr('قبوڵ کرا ✓')),
                            icon: const Icon(Icons.check, color: Colors.white),
                            label: Text(tr('قبوڵکردن'), style: const TextStyle(color: Colors.white)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: VC.red, padding: const EdgeInsets.all(14)),
                            onPressed: _busy ? null : () => _do(() async {
                              await VipService.respond(s, false, widget.account.name);
                              if (mounted) Navigator.pop(context);
                            }),
                            icon: const Icon(Icons.close),
                            label: Text(tr('ڕەتکردنەوە')),
                          ),
                        ),
                      ]),
                    if (c != null && status != VipShift.left) ...[
                      AllergyBanner(c['allergies']),
                      if ((c['location'] ?? '').toString().isNotEmpty && status != VipShift.sent)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('📍 ${(c['location'] ?? '').toString().replaceAll('\n', ' · ')}'),
                              OpenMapButton((c['location'] ?? '').toString()),
                              if ((c['phone'] ?? '').toString().isNotEmpty)
                                TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${c['phone']}')), icon: const Icon(Icons.call, color: VC.green), label: Text('${c['phone']}', textDirection: TextDirection.ltr)),
                            ]),
                          ),
                        ),
                    ],
                    if (status == VipShift.accepted && open)
                      VPrimaryButton(
                        onPressed: _busy ? null : () => _do(() async {
                          final (lat, lng) = await _gps();
                          await VipService.arrive(s, widget.account.name, lat: lat, lng: lng);
                        }, ok: tr('گەیشتنەکەت تۆمار کرا ✓')),
                        label: Text(tr('📍 گەیشتم')),
                      ),
                    if (status == VipShift.arrived && c != null) ..._working(context, s, c),
                    if (status == VipShift.left)
                      _card(Icons.check_circle, tr('شەفتەکە تەواو بوو'), [
                        Text(tr('گەیشتن: {0}', [_dt(s['arrivedAt'])])),
                        Text(tr('ڕۆیشتن: {0}', [_dt(s['leftAt'])])),
                        Text(tr('کاتژمێری حیسابکراو: {0} ({1} ← {2})', [s['hours'] ?? 0, _dt(s['countFrom']), _dt(s['countTo'])]), style: const TextStyle(fontWeight: FontWeight.bold)),
                      ], color: VC.green),
                    if (c != null && status != VipShift.sent && status != VipShift.left) ...[
                      const SizedBox(height: 10),
                      _planBox(context, caseId, c),
                      _NotesList(caseId: caseId),
                    ],
                  ]);
                },
              ),
              if (_busy) const Positioned.fill(child: ColoredBox(color: Color(0x88FFFFFF), child: Center(child: CircularProgressIndicator(color: _gold)))),
            ]);
          },
        ),
      );

  Widget _planBox(BuildContext context, String caseId, Map<String, dynamic> c) {
    final plan = VipService.mapOf(c['vipPlan']);
    final req = VipService.mapOf(c['vipRequest']);
    return _card(Icons.event_note, tr('داواکاری و پلان'), [
      Text(tr('داواکاری: {0}', [vipRequestSummary(req)])),
      if ((req['note'] ?? '').toString().isNotEmpty) Text('📝 ${req['note']}'),
      const Divider(),
      if (plan.isEmpty)
        Text(tr('هێشتا پلان نییە. ئەگەر پەرستاری یەکەمیت، لەگەڵ خێزانەکە دیاری بکە.'), style: const TextStyle(color: VC.orange))
      else ...[
        Text('${plan['status'] == 'approved' ? tr('✓ پەسەندکراو') : tr('⏳ چاوەڕێی ڕەزامەندی')}: ${vipRequestSummary(plan)}', style: const TextStyle(fontWeight: FontWeight.bold)),
        if ((plan['needs'] ?? '').toString().isNotEmpty) Text(tr('پێویستییەکان: {0}', [plan['needs']])),
        if ((plan['note'] ?? '').toString().isNotEmpty) Text('📝 ${plan['note']}'),
      ],
      if (plan['status'] != 'approved')
        TextButton.icon(
          onPressed: () => vipPlanDialog(context, caseId, c, widget.account.name),
          icon: const Icon(Icons.edit_calendar, color: _gold),
          label: Text(plan.isEmpty ? tr('نووسینی پلان (ڕۆژ، کات، پێویستییەکان)') : tr('گۆڕینی پلان')),
        ),
    ]);
  }

  List<Widget> _working(BuildContext context, Map<String, dynamic> s, Map<String, dynamic> c) => [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _bill,
          builder: (context, bs) {
            final b = bs.data?.data() ?? const <String, dynamic>{};
            final h = VipService.outstandingHours(b);
            // قەرز: ٢٤ کاتژمێری تەواو کە هێشتا واسڵ نەکراوە
            if (h < 24 || VipService.outstanding(b) <= 0) return const SizedBox.shrink();
            return Card(
              color: VC.redSoft,
              child: ListTile(
                leading: vIcon(Icons.receipt_long, VC.red),
                title: Text(tr('پارەی وەرنەگیراو (قەرز): {0} کاتژمێر', [h]), style: const TextStyle(fontWeight: FontWeight.bold, color: VC.red)),
                subtitle: Text(tr('تکایە پارەکە وەربگرە و واسڵ بکە.')),
                trailing: ElevatedButton(onPressed: () => _askReceipt(context, s, c, all: false, required: false), child: Text(tr('واسڵ'))),
              ),
            );
          },
        ),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(14)),
              onPressed: () => _entryDialog(context, s, c),
              icon: const Icon(Icons.monitor_heart, color: VC.red),
              label: Text(tr('پێوانە و تێبینی')),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        VPrimaryButton(onPressed: _busy ? null : () => _leave(context, s, c), label: Text(tr('🏁 ڕۆیشتم'))),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr('کاتژمێر بە سەری کاتژمێر حیساب دەکرێت (نەک بە خولەک). ئەگەر پەرستاری دواتر دوا کەوت، بمێنەرەوە تا دێت.'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: VC.muted)),
        ),
      ];

  Future<void> _entryDialog(BuildContext context, Map<String, dynamic> s, Map<String, dynamic> c) async {
    final keys = {'bp': tr('فشار (120/80)'), 'pulse': tr('لێدانی دڵ'), 'sugar': tr('شەکر'), 'temp': tr('پلەی گەرمی'), 'spo2': 'SpO₂', 'resp': tr('هەناسە')};
    final ctrl = {for (final k in keys.keys) k: TextEditingController()};
    final meds = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('پێوانە و تێبینی')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in keys.entries)
                  SizedBox(width: 130, child: TextField(controller: ctrl[e.key], keyboardType: TextInputType.text, decoration: InputDecoration(labelText: e.value, isDense: true, border: const OutlineInputBorder()))),
              ]),
              const SizedBox(height: 8),
              TextField(controller: meds, decoration: InputDecoration(labelText: tr('دەرمانی دراو'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: note, maxLines: 3, decoration: InputDecoration(labelText: tr('تێبینی'), border: const OutlineInputBorder())),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوتکردن'))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final v = {for (final e in ctrl.entries) e.key: e.value.text};
    if (v.values.every((x) => x.trim().isEmpty) && meds.text.trim().isEmpty && note.text.trim().isEmpty) return;
    await _do(() => VipService.addEntry(caseId: s['caseId'].toString(), c: c, byName: widget.account.name, staffPhone: widget.account.phone, vitals: v, meds: meds.text, note: note.text),
        ok: tr('پاشەکەوت کرا ✓'));
  }

  Future<void> _leave(BuildContext context, Map<String, dynamic> s, Map<String, dynamic> c) async {
    final report = TextEditingController();
    final (_, _, hours) = VipService.countedHours(s, c, DateTime.now());
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('ڕۆیشتم')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('کاتژمێری ئەم شەفتە: {0}', [hours]), style: const TextStyle(fontWeight: FontWeight.bold, color: _gold)),
          const SizedBox(height: 8),
          TextField(
            controller: report,
            maxLines: 4,
            decoration: InputDecoration(labelText: tr('ڕاپۆرتی کۆتایی شەفت (بۆ پەرستاری دواتر)'), border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            onPressed: () {
              if (report.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تکایە ڕاپۆرتەکە بنووسە'))));
                return;
              }
              Navigator.pop(dc, true);
            },
            child: Text(tr('ڕۆیشتم')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    var done = false;
    await _do(() async {
      final (lat, lng) = await _gps();
      await VipService.leave(s, c, widget.account.name, report.text.trim(), lat: lat, lng: lng);
      done = true;
    }, ok: tr('ڕۆیشتنەکەت تۆمار کرا ✓'));
    if (!done || !context.mounted) return;
    // واسڵ: ١ ڕۆژ ← هەمووی و داخستن؛ چەند ڕۆژ ← هەر ٢٤ کاتژمێر، یان هەمووی لە کۆتا شەفت
    final plan = VipService.effectivePlan(c);
    final hourly = VipService.isHourly(plan);
    final last = !VipService.slotsOf(plan).any((x) => x.$1.isAfter(DateTime.now()));
    try {
      await _askReceipt(context, s, c, all: hourly || last, required: hourly, closeAfter: hourly);
    } finally {
      _released = true;
      await VipService.release(s);
    }
  }

  Future<void> _askReceipt(BuildContext context, Map<String, dynamic> s, Map<String, dynamic> c, {required bool all, required bool required, bool closeAfter = false}) async {
    final caseId = s['caseId'].toString();
    Map<String, dynamic> b = const {};
    try {
      b = (await VipService.billing.doc(caseId).get()).data() ?? const {};
    } catch (_) {}
    final outH = VipService.outstandingHours(b), out = VipService.outstanding(b);
    if (((b['rate'] as num?) ?? 0) <= 0) {
      if (outH > 0) {
        await FirebaseService.notify(audience: 'managers', title: '⭐ نرخی VIP دانەنراوە', body: '${c['patientName'] ?? ''} — ${widget.account.name}', caseId: caseId);
        if (context.mounted) _snack(context, tr('نرخ هێشتا لەلایەن بەڕێوەبەرەوە دانەنراوە؛ ئاگادار کرایەوە.'), VC.orange);
      }
      if (closeAfter && context.mounted) await _run(context, () => VipService.closeCase(caseId, c));
      return;
    }
    final hours = all ? outH : (outH ~/ 24) * 24;
    if (hours <= 0 || out <= 0) {
      if (closeAfter && context.mounted) await _run(context, () => VipService.closeCase(caseId, c));
      return;
    }
    final amount = all ? out : (out * hours / outH).round();
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: !required,
      builder: (dc) => AlertDialog(
        title: Text(tr('وەرگرتنی پارە و واسڵ')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('{0} کاتژمێر', [hours]), style: const TextStyle(fontSize: 16)),
          Text(_m(amount), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: VC.green)),
          const SizedBox(height: 6),
          Text(tr('ئەم بڕە بە کاش لە خێزانی نەخۆش وەربگرە.'), textAlign: TextAlign.center, style: const TextStyle(color: VC.muted)),
          if (!required) Text(tr('ئەگەر ئێستا وەرنەگیرا، وەک قەرز دەمێنێتەوە و پەرستاری دواتر دەیبینێت.'), textAlign: TextAlign.center, style: const TextStyle(color: VC.orange, fontSize: 12)),
        ]),
        actions: [
          if (!required) TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('دواتر'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: VC.green),
            onPressed: () => Navigator.pop(dc, true),
            child: Text(tr('وەرمگرت، واسڵ بکە'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _do(() async {
      final no = await VipService.receipt(caseId: caseId, c: c, staffName: widget.account.name, amount: amount, hours: hours);
      if (closeAfter) await VipService.closeCase(caseId, c);
      if (context.mounted) _snack(context, tr('واسڵ {0} دەرکرا ✓', [no]));
    });
  }
}

// ================================================================ خشتەی ڕۆژانە: کاتە نەنێردراوەکانی VIP
class VipPendingList extends StatelessWidget {
  const VipPendingList({super.key});

  @override
  Widget build(BuildContext context) => LiveQuery(
        create: VipService.streamOpenVipCases,
        builder: (context, snap) {
          final rows = <(String, Map<String, dynamic>, DateTime, DateTime)>[];
          for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
            for (final s in VipService.pendingSlots(d.data())) {
              rows.add((d.id, d.data(), s.$1, s.$2));
            }
          }
          if (rows.isEmpty) return const SizedBox.shrink();
          rows.sort((a, b) => a.$3.compareTo(b.$3));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(tr('⭐ شەفتەکانی VIP'), style: const TextStyle(fontWeight: FontWeight.w900, color: _gold, fontSize: 16)),
            ),
            for (final r in rows)
              Card(
                color: _goldSoft,
                child: ListTile(
                  leading: vIcon(Icons.workspace_premium, _gold),
                  title: Text('${r.$2['patientName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${AppStore.formatDate(r.$3)} ← ${_hh(r.$4.hour)}'),
                  trailing: const Icon(Icons.send, color: _gold),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: r.$1, viewer: CaseViewer.manager))),
                ),
              ),
          ]);
        },
      );
}

int vipPendingCount(Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs) => docs.fold(0, (n, d) => n + VipService.pendingSlots(d.data()).length);
