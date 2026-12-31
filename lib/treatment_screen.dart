import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'main.dart'; // بۆ سیستمی زمانەکان
import 'app_store.dart';
import 'firebase_service.dart';
import 'catalog.dart';
import 'location_helper.dart';
import 'emergency_screens.dart';
import 'patient_extras.dart';
import 'tr.dart';
import 'contact_screens.dart';
import 'notifications_screen.dart';
import 'case_detail_screen.dart' show CaseViewer;

// داواکاری خزمەتگوزاری (2026-12-28):
// ١. بۆ کێیە؟ (خۆم، دایکم، باوکم ...) — بۆ کەسێکی تر: ناوی سیانی، تەمەن، شوێنی خۆی
// ٢. جۆر: چارەسەر یان فەحس (تابی فەحس لێرەدا تێکەڵ کرا؛ ئەنجامەکان لە پڕۆفایلن)
// ٣. دووبارە داواکردنەوەی داواکارییەکانی پێشوو
// ٤. پێش ناردن: دڵنیابوون + بینینی شوێن و گۆڕینی
class TreatmentScreen extends StatefulWidget {
  final UserAccount account;

  const TreatmentScreen({super.key, required this.account});

  @override
  State<TreatmentScreen> createState() => _TreatmentScreenState();
}

class _TreatmentScreenState extends State<TreatmentScreen> {
  static const Color _teal = VC.teal;
  String _kind = 'treatment'; // treatment | lab
  final Set<String> _selected = {}; // ناسنامەی چارەسەر
  final Set<String> _selectedTests = {}; // ناوی فەحس
  Map<String, String> _testIdsByName = {};
  DateTime? _date;
  int? _hour;
  bool _busy = false;

  String _relation = 'self';
  String? _memberId; // ئەندامی پاشەکەوتکراو
  final _memberName = TextEditingController();
  final _memberAge = TextEditingController();
  final _memberOtherDisease = TextEditingController();
  final Set<String> _memberDiseases = {};
  Map<String, dynamic> _memberAllergies = {};
  int _formGen = 0; // بۆ دروستکردنەوەی بەشی هەستیاری کاتێک ئەندام دەگۆڕدرێت
  List<Map<String, dynamic>> _family = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _familySub;

  @override
  void initState() {
    super.initState();
    _familySub = FirebaseService.familyOf(widget.account.uid).snapshots().listen((q) {
      if (!mounted) return;
      setState(() => _family = [for (final d in q.docs) {...d.data(), 'id': d.id}]);
    }, onError: (_) {});
  }

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _testsStream = FirebaseService.streamLabTests();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _myCases = FirebaseService.streamCasesOfPatient(widget.account.uid);

  UserAccount get acc => widget.account;

  @override
  void dispose() {
    _familySub?.cancel();
    _memberName.dispose();
    _memberAge.dispose();
    _memberOtherDisease.dispose();
    super.dispose();
  }

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  String _hourLabel(int h) => '${h.toString().padLeft(2, '0')}:00';
  dynamic _dateTs() => _date == null ? null : AppStore.timestampOf(_date!);

  List<Map<String, dynamic>> get _membersOfRelation => _family.where((m) => m['relation'] == _relation).toList();

  void _clearMember() {
    _memberId = null;
    _memberName.clear();
    _memberAge.clear();
    _memberOtherDisease.clear();
    _memberDiseases.clear();
    _memberAllergies = {};
    _formGen++;
  }

  void _selectRelation(String r) {
    setState(() {
      _relation = r;
      final list = _membersOfRelation;
      if (list.isNotEmpty) {
        _useMember(list.first);
      } else {
        _clearMember();
      }
    });
  }

  void _useMember(Map<String, dynamic> m) {
    _memberId = (m['id'] ?? '').toString();
    _memberName.text = (m['name'] ?? '').toString();
    _memberAge.text = (m['age'] ?? '').toString();
    final known = Catalog.active(Catalog.diseases).map((d) => d.id).toSet();
    final list = ((m['chronicDiseases'] as List?) ?? const []).map((e) => e.toString()).toList();
    _memberDiseases
      ..clear()
      ..addAll(list.where(known.contains));
    _memberOtherDisease.text = list.where((e) => !known.contains(e)).join('، ');
    _memberAllergies = m['allergies'] is Map ? Map<String, dynamic>.from(m['allergies'] as Map) : {};
    _formGen++;
  }

  Map<String, dynamic>? get _currentMember =>
      _memberId == null ? null : _family.firstWhere((m) => m['id'] == _memberId, orElse: () => <String, dynamic>{});

  // ---------------------------------------------------------------- دووبارە داواکردنەوە
  void _repeat(Map<String, dynamic> c) {
    setState(() {
      _kind = c['type'] == 'lab' ? 'lab' : 'treatment';
      _selected
        ..clear()
        ..addAll(((c['serviceIds'] as List?) ?? const []).map((e) => e.toString()));
      _selectedTests
        ..clear()
        ..addAll(_kind == 'lab' ? ((c['labTests'] as List?) ?? const []).map((e) => e.toString()) : const <String>[]);
      final rel = (c['relation'] ?? 'self').toString();
      _relation = relationsKu.containsKey(rel) ? rel : 'self';
      if (_relation != 'self') {
        final m = _family.firstWhere((m) => m['id'] == c['subjectKey'], orElse: () => <String, dynamic>{});
        if (m.isNotEmpty) {
          _useMember(m);
        } else {
          _clearMember();
          _memberName.text = (c['patientName'] ?? '').toString();
          _memberAge.text = (c['age'] ?? '').toString();
        }
      }
      _date = null;
      _hour = null;
    });
    _snack(tr('هەمان داواکاری هەڵبژێردرا؛ ڕۆژ و کات دیاری بکە و بینێرە.'), _teal);
  }

  // ---------------------------------------------------------------- ناردن
  Future<void> _send() async {
    final lang = AppLocalization.currentLang;
    final items = Catalog.active(Catalog.treatments).where((t) => _selected.contains(t.id)).toList();
    final isLab = _kind == 'lab';
    if (!isLab && items.isEmpty) {
      _snack(AppLocalization.get('select_service_error'), VC.orange);
      return;
    }
    if (isLab && _selectedTests.isEmpty) {
      _snack(AppLocalization.get('select_test_error'), VC.orange);
      return;
    }
    if (_date == null || _hour == null) {
      _snack(AppLocalization.get('select_date_time_error'), VC.orange);
      return;
    }
    if (_relation != 'self') {
      if (AppStore.normalizeName(_memberName.text).split(' ').length < 3) {
        _snack(tr('تکایە ناوی سیانی نەخۆشەکە بنووسە'), VC.orange);
        return;
      }
      if (AppStore.parseAge(_memberAge.text) == null) {
        _snack(tr('تکایە تەمەنی نەخۆشەکە بنووسە'), VC.orange);
        return;
      }
    }

    // شوێن: پاشەکەوتکراوی ئەو کەسە، یان ئەوەی ئێستا دیاری دەکرێت
    final member = _relation == 'self' ? null : _currentMember;
    String location = _relation == 'self' ? acc.homeLocation : ((member?['location'] ?? '').toString());
    if (location.isEmpty && _relation == 'self' && acc.address.isNotEmpty) location = acc.address;
    final addressCtrl = TextEditingController(text: location.split('\nGPS:').first);
    String gps = RegExp(r'GPS: (.+)$').firstMatch(location)?.group(1) ?? '';
    bool saveLocation = true;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('دڵنیایت لە ناردنی داواکاری؟'), style: const TextStyle(color: _teal, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('بۆ: {0}', [_relation == 'self' ? acc.name : '${AppStore.normalizeName(_memberName.text)} (${relationLabel(_relation)})']),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                if (isLab)
                  for (final t in _selectedTests) Text('🧪 $t')
                else
                  for (final t in items) Text('• ${t.name(lang)}'),
                const SizedBox(height: 8),
                Text('${AppLocalization.get('requested_time_label')}: ${AppStore.formatDay(_dateTs())} · ${_hourLabel(_hour!)}'),
                const Divider(height: 22),
                Text(tr('📍 شوێنی نەخۆش'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
                const SizedBox(height: 6),
                TextField(
                  controller: addressCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: tr('ناونیشان (گەڕەک، کۆڵان، نزیک ...)'), border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 6),
                Text(gps.isEmpty ? tr('هێشتا GPS دیاری نەکراوە') : 'GPS: $gps',
                    textDirection: TextDirection.ltr, style: TextStyle(color: gps.isEmpty ? VC.orange : _teal, fontWeight: FontWeight.bold)),
                OutlinedButton.icon(
                  onPressed: () async {
                    final p = await getCurrentPositionOrShowError(context);
                    if (p != null) setD(() => gps = formatPosition(p));
                  },
                  icon: const Icon(Icons.my_location, color: _teal),
                  label: Text(gps.isEmpty ? tr('دیاریکردنی شوێنی ئێستام') : tr('گۆڕین بۆ شوێنی ئێستام')),
                ),
                CheckboxListTile(
                  value: saveLocation,
                  contentPadding: EdgeInsets.zero,
                  activeColor: _teal,
                  title: Text(tr('ئەم شوێنە بۆ جاری داهاتوو پاشەکەوت بکە'), style: const TextStyle(fontSize: 13)),
                  onChanged: (v) => setD(() => saveLocation = v ?? true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalization.get('cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: () {
                if (gps.isEmpty && addressCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تکایە شوێن دیاری بکە'))));
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(tr('دڵنیام، بینێرە'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final finalLocation = '${addressCtrl.text.trim()}${gps.isNotEmpty ? '\nGPS: $gps' : ''}'.trim();

    setState(() => _busy = true);
    try {
      Map<String, dynamic>? forMember;
      if (_relation != 'self') {
        final diseases = _memberDiseases.toList();
        final other = _memberOtherDisease.text.trim();
        if (other.isNotEmpty) diseases.add(other);
        forMember = {
          'id': _memberId ?? 'm${DateTime.now().millisecondsSinceEpoch}',
          'relation': _relation,
          'name': AppStore.normalizeName(_memberName.text),
          'age': AppStore.parseAge(_memberAge.text)!.toString(),
          'chronicDiseases': diseases,
          'allergies': cleanAllergies(_memberAllergies),
          'location': saveLocation ? finalLocation : (member?['location'] ?? ''),
        };
      }
      await FirebaseService.createCase(
        patient: acc,
        type: isLab ? 'lab' : 'treatment',
        services: isLab ? _selectedTests.toList() : items.map((t) => t.nameKu).toList(),
        serviceIds: isLab ? const [] : items.map((t) => t.id).toList(),
        labTestIds: isLab ? _selectedTests.map((n) => _testIdsByName[n] ?? '').where((id) => id.isNotEmpty).toList() : const [],
        location: finalLocation,
        requestedDate: _date,
        requestedHour: _hour,
        forMember: forMember,
      );
      // پاشەکەوتکردنی ئەندام / شوێن بۆ جاری داهاتوو
      final update = <String, dynamic>{};
      if (forMember != null) {
        final id = forMember['id'] as String;
        _memberId = id;
        try {
          await FirebaseService.familyOf(acc.uid).doc(id).set({...forMember}..remove('id'));
        } catch (_) {}
      } else if (saveLocation) {
        acc.homeLocation = finalLocation;
        update['homeLocation'] = finalLocation;
      }
      if (update.isNotEmpty) {
        try {
          await FirebaseService.users.doc(acc.uid).update(update);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _selected.clear();
        _selectedTests.clear();
        _date = null;
        _hour = null;
      });
      _snack(isLab ? AppLocalization.get('lab_request_sent_desc') : AppLocalization.get('request_success_msg'), VC.green);
    } catch (e) {
      if (mounted) _snack('${AppLocalization.get('generic_error')}\n$e', VC.red);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------- بەشەکان
  Widget _forWhom() {
    final members = _membersOfRelation;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('ئەم داواکارییە بۆ کێیە؟'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final r in relationsKu.keys)
                ChoiceChip(
                  label: Text(relationLabel(r)),
                  selected: _relation == r,
                  selectedColor: VC.tealSoft,
                  onSelected: (_) => _selectRelation(r),
                ),
            ]),
            if (_relation != 'self') ...[
              const SizedBox(height: 10),
              if (members.length > 1 || (members.isNotEmpty && _memberId == null))
                Wrap(spacing: 6, children: [
                  for (final m in members)
                    ChoiceChip(
                      label: Text((m['name'] ?? '').toString()),
                      selected: _memberId == m['id'],
                      onSelected: (_) => setState(() => _useMember(m)),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.person_add, size: 18),
                    label: Text(tr('کەسێکی تر')),
                    onPressed: () => setState(_clearMember),
                  ),
                ]),
              const SizedBox(height: 6),
              TextField(
                controller: _memberName,
                decoration: InputDecoration(labelText: tr('ناوی سیانی نەخۆش'), border: const OutlineInputBorder(), isDense: true, prefixIcon: vIcon(Icons.badge_outlined, VC.navy, size: 34)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _memberAge,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('تەمەنی نەخۆش'), border: const OutlineInputBorder(), isDense: true, prefixIcon: vIcon(Icons.cake_outlined, VC.navy, size: 34)),
              ),
              const SizedBox(height: 10),
              // نەخۆشی درێژخایەن و هەستیاری ئەو کەسە
              Text(AppLocalization.get('chronic_diseases'), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final d in Catalog.active(Catalog.diseases))
                  FilterChip(
                    label: Text(d.name(AppLocalization.currentLang)),
                    selected: _memberDiseases.contains(d.id),
                    selectedColor: VC.tealSoft,
                    onSelected: (v) => setState(() => v ? _memberDiseases.add(d.id) : _memberDiseases.remove(d.id)),
                  ),
              ]),
              const SizedBox(height: 6),
              TextField(
                controller: _memberOtherDisease,
                decoration: InputDecoration(labelText: AppLocalization.get('other_disease_note'), border: const OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 8),
              AllergyEditor(key: ValueKey('al$_formGen'), value: _memberAllergies),
              const SizedBox(height: 4),
              Text(tr('شوێنی ئەم نەخۆشە لە کاتی ناردندا دیاری دەکەیت.'), style: const TextStyle(fontSize: 12, color: VC.muted)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _repeatSection() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _myCases,
      builder: (context, snap) {
        final docs = [...(snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]
            .where((d) => d.data()['type'] == 'treatment' || d.data()['type'] == 'lab')
            .toList()
          ..sort((a, b) {
            final ta = a.data()['createdAt'];
            final tb = b.data()['createdAt'];
            if (ta is! Timestamp) return -1;
            if (tb is! Timestamp) return 1;
            return tb.compareTo(ta);
          });
        // تەنها جیاوازەکان (هەمان خزمەتگوزاری بۆ هەمان کەس یەکجار)
        final seen = <String>{};
        final unique = [
          for (final d in docs)
            if (seen.add('${d.data()['service']}|${d.data()['subjectKey'] ?? 'self'}')) d,
        ].take(3).toList();
        if (unique.isEmpty) return const SizedBox.shrink();
        return Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ExpansionTile(
            leading: vIcon(Icons.replay, VC.purple),
            title: Text(tr('دووبارە داواکردنەوە'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(tr('هەمان داواکاری جاری پێشوو بە یەک دەستلێدان'), style: const TextStyle(fontSize: 12)),
            children: [
              for (final d in unique)
                ListTile(
                  dense: true,
                  title: Text((d.data()['service'] ?? '').toString()),
                  subtitle: Text('${d.data()['patientName'] ?? ''} · ${AppStore.formatDay(d.data()['createdAt'])}'),
                  trailing: TextButton(onPressed: () => _repeat(d.data()), child: Text(tr('دووبارە'))),
                ),
            ],
          ),
        );
      },
    );
  }

  // ئامادەکاری و کاتی ئەنجام (تاقیگە دەیاننووسێت؛ نرخ هەرگیز)
  Widget? _testInfo(Map<String, dynamic>? d) {
    if (d == null) return null;
    final prep = (d['prep'] ?? '').toString();
    final h = d['hours'];
    final parts = [
      if (prep.isNotEmpty) '⚠️ $prep',
      if (h is num && h > 0) tr('ئەنجام دوای نزیکەی {0} کاتژمێر', [h.toString().replaceAll(RegExp(r'\.0$'), '')]),
    ];
    return parts.isEmpty ? null : Text(parts.join('\n'), style: const TextStyle(fontSize: 12));
  }

  Widget _labList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _testsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Text('${AppLocalization.get('generic_error')}\n${snapshot.error}');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
        _testIdsByName = {
          for (final d in snapshot.data!.docs)
            if (d.data()['archived'] != true) (d.data()['name'] ?? '').toString(): d.id,
        };
        final tests = _testIdsByName.keys.where((n) => n.isNotEmpty).toList();
        if (tests.isEmpty) return Center(child: Text(AppLocalization.get('no_tests'), style: const TextStyle(color: VC.muted)));
        return Column(children: [
          for (final name in tests)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: CheckboxListTile(
                activeColor: _teal,
                value: _selectedTests.contains(name),
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
                subtitle: _testInfo(snapshot.data!.docs.where((d) => d.id == _testIdsByName[name]).firstOrNull?.data()),
                onChanged: (v) => setState(() => v == true ? _selectedTests.add(name) : _selectedTests.remove(name)),
              ),
            ),
        ]);
      },
    );
  }

  // بانەری سەرەوە (وەک دیزاینەکە): سەوزی کاڵی تێکەڵاو بە شەپۆل، ناو و دڵ
  Widget _hero() => Container(
        height: 165,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF19A7A6), Color(0xFF0B86A0), Color(0xFF6FD3CB)]),
          boxShadow: const [BoxShadow(color: Color(0x400B7FA0), blurRadius: 20, offset: Offset(0, 9))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _HeroWaves())),
            const PositionedDirectional(end: 4, top: 14, child: HeartArt(size: 118)),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 160, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(acc.name, maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.3, fontWeight: FontWeight.w800, shadows: [Shadow(color: Color(0x33000000), blurRadius: 6)])),
                  const SizedBox(height: 10),
                  Container(width: 56, height: 3, decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(2))),
                ],
              ),
            ),
          ],
        ),
      );

  // ڕیزی چوار کارتەکە: چارەسەر، فەحس، فریاکەوتن، نامە بۆ بەڕێوەبەر
  Widget _kindTiles() => Row(
        children: [
          Expanded(child: VTile(icon: Icons.vaccines, color: VC.navy, label: tr('چارەسەر'), selected: _kind == 'treatment', onTap: () => setState(() => _kind = 'treatment'))),
          const SizedBox(width: 10),
          Expanded(child: VTile(icon: Icons.biotech, color: VC.purple, label: tr('فەحس'), selected: _kind == 'lab', onTap: () => setState(() => _kind = 'lab'))),
          const SizedBox(width: 10),
          Expanded(
            child: VTile(
              icon: Icons.emergency,
              color: VC.red,
              label: tr('فریاکەوتن'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientEmergencyScreen(account: acc))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: VTile(
              icon: Icons.forum,
              color: VC.green,
              label: tr('نامەکان'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContactManagerScreen(account: acc))),
            ),
          ),
        ],
      );

  static const _svcColors = [VC.navy, VC.blue, VC.teal, VC.red, VC.purple, VC.green];
  static const _svcIcons = [Icons.vaccines, Icons.home_rounded, Icons.healing, Icons.favorite, Icons.medication, Icons.monitor_heart];

  // خزمەتگوزارییەکان بە شێوەی تۆڕی دوو ستوونی
  Widget _serviceGrid(List treatments, String lang) => LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (i, t) in treatments.indexed)
                SizedBox(
                  width: w,
                  child: GestureDetector(
                    onTap: () => setState(() => _selected.contains(t.id) ? _selected.remove(t.id) : _selected.add(t.id)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                      decoration: BoxDecoration(
                        color: _selected.contains(t.id) ? _svcColors[i % _svcColors.length].withValues(alpha: 0.08) : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: _selected.contains(t.id) ? _svcColors[i % _svcColors.length] : Colors.transparent, width: 1.8),
                        boxShadow: const [BoxShadow(color: Color(0x1410242B), blurRadius: 12, offset: Offset(0, 5))],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(_selected.contains(t.id) ? Icons.check_circle : Icons.radio_button_unchecked, size: 22, color: _selected.contains(t.id) ? _svcColors[i % _svcColors.length] : VC.lineDark),
                              const Spacer(),
                            ],
                          ),
                          sIcon(_svcIcons[i % _svcIcons.length], _svcColors[i % _svcColors.length], 40),
                          const SizedBox(height: 8),
                          Text(t.name(lang), textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: VC.ink)),
                          if (t.desc(lang).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(t.desc(lang), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: VC.muted)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final lang = AppLocalization.currentLang;
    final count = _kind == 'lab' ? _selectedTests.length : _selected.length;
    return Scaffold(
      backgroundColor: VC.bg,
      appBar: VAppBar(
        gradient: true,
        title: ColorFiltered(
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          child: Image.asset('assets/images/logo_word.png', height: 36, semanticLabel: tr('داواکاری خزمەتگوزاری')),
        ),
        actions: [NotificationBell(create: () => FirebaseService.streamMyNotifications(acc.uid), viewer: CaseViewer.patient)],
        centerTitle: true,
      ),
      body: Stack(
        children: [
          ValueListenableBuilder<int>(
            valueListenable: Catalog.version,
            builder: (context, _, __) {
              final treatments = Catalog.active(Catalog.treatments);
              _selected.removeWhere((id) => !treatments.any((t) => t.id == id));
              return ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                children: [
                  const SizedBox(height: 6),
                  _hero(),
                  const SizedBox(height: 14),
                  _kindTiles(),
                  const SizedBox(height: 14),
                  _forWhom(),
                  _repeatSection(),
                  const SizedBox(height: 8),
                  const SizedBox(height: 10),
                  if (_kind == 'treatment') ...[
                    const SizedBox(height: 8),
                    Row(children: [Text(tr('خزمەتگوزارییەکان'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: VC.ink)), const SizedBox(width: 8), sIcon(Icons.grid_view_rounded, VC.navy, 24)]),
                    const SizedBox(height: 10),
                    if (treatments.isEmpty) Center(child: Text(AppLocalization.get('no_treatments'))),
                    _serviceGrid(treatments, lang),
                  ] else
                    _labList(),
                  const SizedBox(height: 10),
                  Text(AppLocalization.get('requested_time_label'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_today, color: _teal),
                          label: Text(_date == null ? AppLocalization.get('pick_day') : AppStore.formatDay(_dateTs())),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _hour,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: AppLocalization.get('pick_hour'),
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          items: [
                            for (var h = 7; h <= 23; h++) DropdownMenuItem(value: h, child: Text(_hourLabel(h))),
                          ],
                          onChanged: (v) => setState(() => _hour = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _teal,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _busy ? null : _send,
                      icon: const Icon(Icons.send, color: Colors.white),
                      label: Text(
                        '${tr('ناردنی داواکاری')}${count == 0 ? '' : ' ($count)'}',
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (_busy)
            Positioned.fill(
              child: Container(
                color: Colors.white.withValues(alpha: 0.8),
                child: const Center(child: CircularProgressIndicator(color: _teal)),
              ),
            ),
        ],
      ),
    );
  }
}

// شەپۆلی سپیی کاڵ لە ناو بانەرەکەدا
class _HeroWaves extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.14);
    canvas.drawPath(
      Path()
        ..moveTo(0, s.height * 0.72)
        ..quadraticBezierTo(s.width * 0.3, s.height * 0.52, s.width * 0.62, s.height * 0.80)
        ..quadraticBezierTo(s.width * 0.85, s.height * 0.98, s.width, s.height * 0.78)
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, s.height * 0.12)
        ..quadraticBezierTo(s.width * 0.35, s.height * 0.32, s.width * 0.7, 0)
        ..lineTo(0, 0)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
