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
import 'request_time.dart';
import 'contact_screens.dart';
import 'notifications_screen.dart';
import 'case_detail_screen.dart' show CaseViewer;
import 'vip_screens.dart';
import 'vip_service.dart';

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
  String _kind = 'treatment'; // treatment | lab | vip
  final VipDraft _vip = VipDraft();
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
    _vip.note.dispose();
    super.dispose();
  }

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }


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
    _snack(tr('هەمان داواکاری هەڵبژێردرا؛ ناردنی داواکاری دابگرە.'), _teal);
  }

  // ---------------------------------------------------------------- ناردن
  Future<void> _send() async {
    final lang = AppLocalization.currentLang;
    final items = Catalog.active(Catalog.treatments).where((t) => _selected.contains(t.id)).toList();
    final isLab = _kind == 'lab';
    final isVip = _kind == 'vip';
    if (isVip) {
      final err = _vip.error();
      if (err != null) {
        _snack(err, VC.orange);
        return;
      }
    } else if (!isLab && items.isEmpty) {
      _snack(AppLocalization.get('select_service_error'), VC.orange);
      return;
    }
    if (isLab && _selectedTests.isEmpty) {
      _snack(AppLocalization.get('select_test_error'), VC.orange);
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
    // ڕۆژ و کات لە پەنجەرەی دڵنیاییدا هەڵدەبژێردرێن (لانیکەم یەک کاتژمێر دوای ئێستا)
    DateTime? pickDay = isValidRequestTime(_date, _hour) ? _date : (requestDays().isEmpty ? null : requestDays().first);
    int? pickHour = isValidRequestTime(_date, _hour) ? _hour : null;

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
                if (isVip) ...[
                  Text(tr('⭐ پەرستاری چاودێری VIP'), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFB8860B))),
                  Text(vipRequestSummary(_vip.toMap())),
                  if (_vip.note.text.trim().isNotEmpty) Text('📝 ${_vip.note.text.trim()}'),
                  const SizedBox(height: 6),
                  Text(tr('بەڕێوەبەر پەیوەندیتان پێوە دەکات بۆ ڕێککەوتن.'), style: const TextStyle(color: VC.muted, fontSize: 12.5)),
                ] else if (isLab)
                  for (final t in _selectedTests) Text('🧪 $t')
                else
                  for (final t in items) Text('• ${t.name(lang)}'),
                if (!isVip) ...[
                  const Divider(height: 22),
                  RequestTimePicker(day: pickDay, hour: pickHour, onChanged: (d, h) => setD(() {
                        pickDay = d;
                        pickHour = h;
                      })),
                ],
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
                if (!isVip && !isValidRequestTime(pickDay, pickHour)) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalization.get('select_date_time_error'))));
                  return;
                }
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
    if (!isVip) {
      _date = pickDay;
      _hour = pickHour;
    }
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
        type: isVip ? VipService.type : (isLab ? 'lab' : 'treatment'),
        services: isVip ? [VipService.serviceName] : (isLab ? _selectedTests.toList() : items.map((t) => t.nameKu).toList()),
        serviceIds: isLab || isVip ? const [] : items.map((t) => t.id).toList(),
        vipRequest: isVip ? _vip.toMap() : null,
        labTestIds: isLab ? _selectedTests.map((n) => _testIdsByName[n] ?? '').where((id) => id.isNotEmpty).toList() : const [],
        location: finalLocation,
        requestedDate: isVip ? VipService.ts(_vip.toMap()['startDay']) : _date,
        requestedHour: isVip ? _vip.startHour : _hour,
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
        if (isVip) _vip.reset();
        _selected.clear();
        _selectedTests.clear();
        _date = null;
        _hour = null;
      });
      _snack(isVip ? tr('داواکاری VIP نێردرا ✓ بەڕێوەبەر بەم زووانە پەیوەندیتان پێوە دەکات.') : isLab ? AppLocalization.get('lab_request_sent_desc') : AppLocalization.get('request_success_msg'), VC.green);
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

  // بانەری سەرەوە: هەمان وێنەی دیزاینەکە (دڵ و ستێتۆسکۆپ)، ناوی نەخۆش لە شوێنی نووسینەکە
  Widget _hero() => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: AspectRatio(
          aspectRatio: 1512 / 784,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/images/hero_banner.jpg', fit: BoxFit.cover),
              Positioned(
                left: 18,
                top: 0,
                bottom: 0,
                width: MediaQuery.sizeOf(context).width * 0.46,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      acc.name,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.35, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0x40004060), blurRadius: 8, offset: Offset(0, 2))]),
                    ),
                    const SizedBox(height: 12),
                    Container(width: 60, height: 2.5, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2))),
                  ],
                ),
              ),
            ],
          ),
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
              icon: Icons.rate_review,
              color: VC.green,
              label: tr('ڕەخنە و پێشنیار'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContactManagerScreen(account: acc))),
            ),
          ),
        ],
      );

  // کارتی پانی VIP (لە ژێر چوار کارتەکە)
  Widget _vipTile() {
    const gold = Color(0xFFB8860B);
    final on = _kind == 'vip';
    return GestureDetector(
      onTap: () => setState(() => _kind = on ? 'treatment' : 'vip'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: on ? const [Color(0xFFB8860B), Color(0xFFD4A62A)] : const [Color(0xFFFBF3DC), Color(0xFFFFF9EA)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: gold, width: on ? 0 : 1.2),
          boxShadow: const [BoxShadow(color: Color(0x1410242B), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: Row(children: [
          Icon(Icons.workspace_premium, size: 34, color: on ? Colors.white : gold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('پەرستاری چاودێری VIP'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: on ? Colors.white : gold)),
              Text(tr('پەرستار لە ماڵەکەتان دەمێنێتەوە · ١٢ یان ٢٤ کاتژمێر'), style: TextStyle(fontSize: 12, color: on ? Colors.white : VC.slate)),
            ]),
          ),
          Icon(on ? Icons.check_circle : Icons.chevron_left, color: on ? Colors.white : gold),
        ]),
      ),
    );
  }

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
    final count = _kind == 'lab' ? _selectedTests.length : _kind == 'vip' ? 0 : _selected.length;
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
                  const SizedBox(height: 12),
                  _vipTile(),
                  const SizedBox(height: 14),
                  _forWhom(),
                  _repeatSection(),
                  const SizedBox(height: 8),
                  const SizedBox(height: 10),
                  if (_kind == 'vip')
                    VipRequestFields(draft: _vip, onChanged: () => setState(() {}))
                  else if (_kind == 'treatment') ...[
                    const SizedBox(height: 8),
                    Row(children: [Text(tr('خزمەتگوزارییەکان'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: VC.ink)), const SizedBox(width: 8), sIcon(Icons.grid_view_rounded, VC.navy, 24)]),
                    const SizedBox(height: 10),
                    if (treatments.isEmpty) Center(child: Text(AppLocalization.get('no_treatments'))),
                    _serviceGrid(treatments, lang),
                  ] else
                    _labList(),
                  const SizedBox(height: 10),
                  const SizedBox(height: 18),
                  VPrimaryButton(
                    onPressed: _busy ? null : _send,
                    label: Text('${tr('ناردنی داواکاری')}${count == 0 ? '' : ' ($count)'}'),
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

