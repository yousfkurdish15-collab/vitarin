// emergency_screens.dart
// فریاکەوتنی خێرا: دوگمەی سووری نەخۆش، بەڕێوەبردنی بەڕێوەبەر/ئادمین، ئاگاداری ستاف، و لیستی خەفەر.
import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_store.dart';
import 'catalog.dart';
import 'contact_service.dart';
import 'firebase_service.dart';
import 'location_helper.dart';
import 'media_widgets.dart';
import 'tr.dart';
import 'manager_delete.dart';
import 'resident_service.dart';

const _teal = Color(0xFF2C7A7B);
const _red = Color(0xFFD32F2F);

int _ms(dynamic t) => t is Timestamp ? t.millisecondsSinceEpoch : DateTime.now().millisecondsSinceEpoch;

String _statusText(String s) => switch (s) {
      'new' => tr('نوێ — چاوەڕێی بەڕێوەبەر'),
      'alerted' => tr('ستاف ئاگادار کرایەوە'),
      'dispatched' => tr('ستاف بەڕێوەیە'),
      'closed' => tr('داخراو'),
      _ => s,
    };

Color _statusColor(String s) => switch (s) {
      'new' => _red,
      'alerted' => Colors.orange,
      'dispatched' => Colors.green,
      _ => Colors.grey,
    };

// ================================================================ نەخۆش: دوگمەی سوور
// دوگمەی گەورەی سوور لە سەرەوەی پەڕەی داواکاری خزمەتگوزارییەکان
class EmergencyBigButton extends StatelessWidget {
  final UserAccount account;
  const EmergencyBigButton({super.key, required this.account});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _red,
      elevation: 4,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientEmergencyScreen(account: account))),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
          child: Row(children: [
            const Icon(Icons.emergency, color: Colors.white, size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('🚨 فریاکەوتنی خێرا'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(tr('لە حاڵەتی بەپەلەدا لێرە دابگرە'), style: const TextStyle(color: Colors.white, fontSize: 14)),
              ]),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.white),
          ]),
        ),
      ),
    );
  }
}

class PatientEmergencyScreen extends StatefulWidget {
  final UserAccount account;
  const PatientEmergencyScreen({super.key, required this.account});
  @override
  State<PatientEmergencyScreen> createState() => _PatientEmergencyScreenState();
}

class _PatientEmergencyScreenState extends State<PatientEmergencyScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ContactService.streamPatientEmergencies(widget.account.uid);
  final _note = TextEditingController();
  bool _wantsDoctor = false;
  VoiceClip? _voice;
  Uint8List? _image;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _snack(String t, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final pos = await getCurrentPositionOrShowError(context); // ئەگەر GPS نەبوو، هێشتا دەنێردرێت
      await ContactService.sendEmergency(widget.account,
          lat: pos?.latitude, lng: pos?.longitude, note: _note.text, audio: _voice?.bytes, audioMime: _voice?.mime ?? '', image: _image,
          wantsDoctor: ResidentService.forPatients.value && _wantsDoctor);
      _note.clear();
      setState(() {
        _voice = null;
        _image = null;
      });
      if (mounted) _snack(tr('🚨 داواکەت نێردرا. بەڕێوەبەر ئاگادار کرایەوە.'), Colors.green);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _activeCard(Map<String, dynamic> e) {
    final s = (e['status'] ?? 'new').toString();
    return Card(
      color: _statusColor(s).withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(side: BorderSide(color: _statusColor(s), width: 2), borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(s == 'dispatched' ? Icons.local_hospital : Icons.hourglass_top, color: _statusColor(s)),
            const SizedBox(width: 8),
            Expanded(child: Text(_statusText(s), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: _statusColor(s)))),
          ]),
          const SizedBox(height: 6),
          Text(tr('کات: {0}', [AppStore.formatTimestamp(e['createdAt'])])),
          if (s == 'dispatched') ...[
            const Divider(),
            Text(tr('🚑 {0} لە ماوەی {1} خولەکدا دەگات.', [e['dispatchedName'] ?? '', e['etaMinutes'] ?? '']),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if ((e['messageToPatient'] ?? '').toString().isNotEmpty) Text('💬 ${e['messageToPatient']}'),
          ] else
            Text(tr('تکایە ئارام بە، بە زووترین کات وەڵامت دەدرێتەوە.'), style: const TextStyle(color: Colors.grey)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF5F5),
      appBar: AppBar(backgroundColor: _red, title: Text(tr('🚨 فریاکەوتنی خێرا')), centerTitle: true),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          final docs = (snap.data?.docs ?? const [])
              .where((d) => d.data()['status'] != 'closed')
              .toList()
            ..sort((a, b) => _ms(b.data()['createdAt']).compareTo(_ms(a.data()['createdAt'])));
          return ListView(padding: const EdgeInsets.all(16), children: [
            for (final d in docs) _activeCard(d.data()),
            if (docs.isNotEmpty) const SizedBox(height: 16),
            Text(tr('لە حاڵەتی بەپەلەدا، حاڵەتەکەت بنووسە یان بە دەنگ بینێرە و دوگمەی سوور دابگرە. شوێنەکەت (GPS) خۆکار دەنێردرێت.'),
                style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(labelText: tr('حاڵەتەکە چییە؟ (ئارەزوومەندانە)'), border: const OutlineInputBorder(), filled: true, fillColor: Colors.white),
            ),
            // دکتۆری خولاوە: تەنها کاتێک بەڕێوەبەر بۆ نەخۆشی کردبێتەوە
            ValueListenableBuilder<bool>(
              valueListenable: ResidentService.forPatients,
              builder: (context, on, _) => on
                  ? CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _wantsDoctor,
                      activeColor: _red,
                      title: Text(tr('🩺 دکتۆرم دەوێت')),
                      onChanged: (v) => setState(() => _wantsDoctor = v ?? false),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 8),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
              VoiceRecordButton(color: _red, onRecorded: (v) => setState(() => _voice = v)),
              if (_voice != null) ...[
                VoicePlayer(bytes: _voice!.bytes, mime: _voice!.mime, color: _red),
                IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _voice = null)),
              ],
              IconButton(
                tooltip: tr('کامێرا'),
                icon: const Icon(Icons.photo_camera, color: _red),
                onPressed: () async {
                  final b = await pickSmallImage(context, source: ImageSource.camera);
                  if (b != null) setState(() => _image = b);
                },
              ),
              if (_image != null) ...[
                ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(_image!, width: 48, height: 48, fit: BoxFit.cover)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _image = null)),
              ],
            ]),
            const SizedBox(height: 16),
            SizedBox(
              height: 72,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: _red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(36))),
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                    : const Icon(Icons.emergency, color: Colors.white, size: 34),
                label: Text(tr('ناردنی داوای فریاکەوتن'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر/ئادمین: لیستی فریاکەوتنەکان
class EmergencyListScreen extends StatefulWidget {
  final String byName;
  final bool manager;
  const EmergencyListScreen({super.key, required this.byName, required this.manager});
  @override
  State<EmergencyListScreen> createState() => _EmergencyListScreenState();
}

class _EmergencyListScreenState extends State<EmergencyListScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ContactService.streamAllEmergencies();
  bool _closed = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _red,
        title: Text(tr('🚨 فریاکەوتنەکان')),
        centerTitle: true,
        actions: [
          if (widget.manager)
            IconButton(
              tooltip: tr('ستافی خەفەر'),
              icon: const Icon(Icons.badge),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnDutyScreen())),
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _red));
          final docs = snap.data!.docs.where((d) => (d.data()['status'] == 'closed') == _closed).toList()
            ..sort((a, b) => _ms(b.data()['createdAt']).compareTo(_ms(a.data()['createdAt'])));
          return ListView(padding: const EdgeInsets.all(12), children: [
            Row(children: [
              ChoiceChip(label: Text(tr('چالاک')), selected: !_closed, onSelected: (_) => setState(() => _closed = false)),
              const SizedBox(width: 8),
              ChoiceChip(label: Text(tr('داخراو')), selected: _closed, onSelected: (_) => setState(() => _closed = true)),
            ]),
            if (docs.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(tr('هیچ فریاکەوتنێک نییە'), style: const TextStyle(color: Colors.grey)))),
            for (final d in docs)
              Card(
                child: ListTile(
                  leading: Icon(Icons.emergency, color: _statusColor((d.data()['status'] ?? '').toString())),
                  title: Text('${d.data()['patientName'] ?? ''} · ${d.data()['patientPhone'] ?? ''}'),
                  subtitle: Text('${_statusText((d.data()['status'] ?? '').toString())}\n${AppStore.formatTimestamp(d.data()['createdAt'])}'),
                  isThreeLine: true,
                  trailing: widget.manager
                      ? ManagerDeleteButton(ref: d.reference, what: 'فریاکەوتن', label: '${d.data()['patientName'] ?? ''}')
                      : const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => EmergencyDetailScreen(id: d.id, byName: widget.byName, manager: widget.manager)),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

// زانیارییەکانی داواکە (بۆ بەڕێوەبەر، ئادمین و ستاف)
Widget emergencyInfo(BuildContext context, Map<String, dynamic> e) {
  final audio = e['audio'] is Blob ? (e['audio'] as Blob).bytes : null;
  final img = e['image'] is Blob ? (e['image'] as Blob).bytes : null;
  final lat = e['lat'], lng = e['lng'];
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('👤 ${e['patientName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    SelectableText('📞 ${e['patientPhone'] ?? ''}'),
    Text('🏠 ${e['address'] ?? ''}'),
    if (lat != null && lng != null)
      SelectableText('📍 https://maps.google.com/?q=$lat,$lng', style: const TextStyle(color: Colors.blue))
    else
      Text(tr('📍 شوێنی GPS نەنێردرا'), style: const TextStyle(color: Colors.grey)),
    Text('🕒 ${AppStore.formatTimestamp(e['createdAt'])}'),
    if (e['wantsDoctor'] == true) Text(tr('🩺 نەخۆش داوای دکتۆری کردووە'), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2B6CB0))),
    if ((e['note'] ?? '').toString().isNotEmpty) ...[const SizedBox(height: 6), Text('📝 ${e['note']}', style: const TextStyle(fontSize: 15))],
    if (audio != null) VoicePlayer(bytes: audio, mime: (e['audioMime'] ?? 'audio/webm').toString(), color: _red),
    if (img != null)
      GestureDetector(
        onTap: () => showImageFull(context, img),
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(img, height: 120, fit: BoxFit.cover)),
        ),
      ),
  ]);
}

class EmergencyDetailScreen extends StatefulWidget {
  final String id;
  final String byName;
  final bool manager;
  const EmergencyDetailScreen({super.key, required this.id, required this.byName, required this.manager});
  @override
  State<EmergencyDetailScreen> createState() => _EmergencyDetailScreenState();
}

class _EmergencyDetailScreenState extends State<EmergencyDetailScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream = ContactService.streamEmergency(widget.id);

  void _snack(String t, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

  Future<void> _run(Future<void> Function() f, String ok) async {
    try {
      await f();
      if (mounted) _snack(ok, Colors.green);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  // ستافی خەفەر (بەڕێوەبەر هەموو ستافیش دەبینێت)
  Future<List<Map<String, String>>> _staffChoices() async {
    final duty = await ContactService.onDuty.get();
    final list = <String, Map<String, String>>{
      for (final d in duty.docs.where((d) => ContactService.isDutyActive(d.data())))
        d.id: {'uid': d.id, 'name': (d.data()['name'] ?? '').toString(), 'role': (d.data()['staffRole'] ?? '').toString(), 'duty': '1'},
    };
    if (widget.manager) {
      final all = await FirebaseService.users.where('role', isEqualTo: 'staff').where('status', isEqualTo: 'approved').get();
      for (final d in all.docs) {
        if (d.data()['blocked'] == true || d.data()['deleted'] == true || d.data()['archived'] == true) continue;
        list.putIfAbsent(d.id, () => {'uid': d.id, 'name': (d.data()['name'] ?? '').toString(), 'role': (d.data()['staffRole'] ?? '').toString(), 'duty': ''});
      }
    }
    // ئەکتیڤەکان لە سەرەوە؛ لە ناویاندا دکتۆری خولاوە یەکەم
    final out = list.values.toList()
      ..sort((a, b) {
        final x = (b['duty'] ?? '').compareTo(a['duty'] ?? '');
        if (x != 0) return x;
        return (b['role'] == ResidentService.role ? 1 : 0).compareTo(a['role'] == ResidentService.role ? 1 : 0);
      });
    return out;
  }

  Future<void> _alert(Map<String, dynamic> e) async {
    List<Map<String, String>> choices;
    try {
      choices = await _staffChoices();
    } catch (err) {
      _snack(tr('هەڵە: {0}', [err]), Colors.red);
      return;
    }
    if (!mounted) return;
    final already = ((e['alertedUids'] as List?) ?? const []).map((x) => x.toString()).toSet();
    final picked = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(tr('ئاگادارکردنەوەی ستاف')),
          content: SizedBox(
            width: 360,
            child: choices.isEmpty
                ? Text(tr('هیچ ستافێکی خەفەر دیاری نەکراوە. بەڕێوەبەر لە «ستافی خەفەر» دیارییان دەکات.'))
                : ListView(shrinkWrap: true, children: [
                    for (final s in choices)
                      CheckboxListTile(
                        value: picked.contains(s['uid']) || already.contains(s['uid']),
                        onChanged: already.contains(s['uid']) ? null : (v) => setD(() => v == true ? picked.add(s['uid']!) : picked.remove(s['uid'])),
                        title: Text('${s['duty'] == '1' ? '⭐ ' : ''}${s['name']}'),
                        subtitle: Text(
                            '${Catalog.nameOf(Catalog.staffRoles, s['role'] ?? '')}${already.contains(s['uid']) ? ' · ${tr('ئاگادار کراوە')}' : ''}'),
                      ),
                  ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _red),
              onPressed: picked.isEmpty ? null : () => Navigator.pop(c, true),
              child: Text(tr('ئاگادارکردنەوە'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final staff = choices.where((s) => picked.contains(s['uid'])).toList();
    await _run(() => ContactService.alertStaff(widget.id, e, staff, widget.byName), tr('ستاف ئاگادار کرایەوە ✓'));
  }

  Future<void> _dispatch(Map<String, dynamic> e) async {
    final ready = ((e['readyNames'] as List?) ?? const []).map((x) => x.toString()).toList();
    final alerted = ((e['alertedNames'] as List?) ?? const []).map((x) => x.toString()).toList();
    final names = {...ready, ...alerted}.toList();
    String? name = ready.isNotEmpty ? ready.first : (names.isNotEmpty ? names.first : null);
    final minutes = TextEditingController(text: '15');
    final msg = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(tr('ناردنی ستاف بۆ نەخۆش')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (names.isEmpty) Text(tr('سەرەتا ستاف ئاگادار بکەرەوە.'), style: const TextStyle(color: Colors.orange)),
            for (final n in names)
              RadioListTile<String>(
                value: n,
                groupValue: name,
                onChanged: (v) => setD(() => name = v),
                title: Text(n),
                subtitle: ready.contains(n) ? Text(tr('✅ ئامادەیە'), style: const TextStyle(color: Colors.green)) : null,
              ),
            TextField(controller: minutes, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('لە ماوەی چەند خولەکدا دەگات؟'))),
            TextField(controller: msg, decoration: InputDecoration(labelText: tr('نامە بۆ نەخۆش (ئارەزوومەندانە)'))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              onPressed: name == null ? null : () => Navigator.pop(c, true),
              child: Text(tr('ناردن و ئاگادارکردنەوەی نەخۆش'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (ok != true || name == null) return;
    final m = int.tryParse(AppStore.normalizeDigits(minutes.text.trim())) ?? 15;
    await _run(() => ContactService.dispatch(widget.id, e, name!, m, msg.text, widget.byName), tr('نەخۆش ئاگادار کرایەوە ✓'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _red, title: Text(tr('🚨 فریاکەوتن')), centerTitle: true),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          final e = snap.data?.data();
          if (e == null) return const Center(child: CircularProgressIndicator(color: _red));
          final s = (e['status'] ?? '').toString();
          final alerted = ((e['alertedNames'] as List?) ?? const []).join('، ');
          final ready = ((e['readyNames'] as List?) ?? const []).join('، ');
          return ListView(padding: const EdgeInsets.all(16), children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: _statusColor(s).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
              child: Text(_statusText(s), style: TextStyle(color: _statusColor(s), fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(14), child: emergencyInfo(context, e))),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('ئاگادارکراوەکان: {0}', [alerted.isEmpty ? '-' : alerted])),
                  Text(tr('ئامادەن: {0}', [ready.isEmpty ? '-' : ready]), style: const TextStyle(color: Colors.green)),
                  if (s == 'dispatched') Text(tr('🚑 نێردرا: {0} · {1} خولەک', [e['dispatchedName'] ?? '', e['etaMinutes'] ?? ''])),
                  if ((e['handledBy'] ?? '').toString().isNotEmpty) Text(tr('بەڕێوەبردن لەلایەن: {0}', [e['handledBy']]), style: const TextStyle(color: Colors.grey)),
                ]),
              ),
            ),
            if (s != 'closed') ...[
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, minimumSize: const Size.fromHeight(50)),
                onPressed: () => _alert(e),
                icon: const Icon(Icons.notifications_active, color: Colors.white),
                label: Text(tr('١. ئاگادارکردنەوەی ستاف (خەفەر)'), style: const TextStyle(color: Colors.white, fontSize: 16)),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size.fromHeight(50)),
                onPressed: () => _dispatch(e),
                icon: const Icon(Icons.local_hospital, color: Colors.white),
                label: Text(tr('٢. ناردنی ستاف و ئاگادارکردنەوەی نەخۆش'), style: const TextStyle(color: Colors.white, fontSize: 16)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                onPressed: () => _run(() => ContactService.closeEmergency(widget.id, e, widget.byName), tr('داخرا ✓')),
                icon: const Icon(Icons.check_circle),
                label: Text(tr('٣. داخستنی حاڵەتەکە')),
              ),
            ],
          ]);
        },
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر: ستافی خەفەر
class OnDutyScreen extends StatefulWidget {
  const OnDutyScreen({super.key});
  @override
  State<OnDutyScreen> createState() => _OnDutyScreenState();
}

class _OnDutyScreenState extends State<OnDutyScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _users = FirebaseService.users.where('role', isEqualTo: 'staff').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _duty = ContactService.streamOnDuty();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('ستافی خەفەر')), centerTitle: true),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _duty,
        builder: (context, dutySnap) {
          final dutyDocs = {for (final d in dutySnap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) d.id: d.data()};
          final onIds = dutyDocs.entries.where((e) => ContactService.isDutyActive(e.value)).map((e) => e.key).toSet();
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _users,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
              final staff = snap.data!.docs
                  .map((d) => UserAccount.fromMap(d.id, d.data()))
                  .where((u) => u.status == 'approved' && !u.blocked && !u.deleted && !u.archived)
                  .toList();
              return ListView(padding: const EdgeInsets.all(12), children: [
                Text(tr('ئەو ستافانەی ئەمڕۆ خەفەرن دیاری بکە. لە کاتی فریاکەوتندا، ئادمینیش دەتوانێت ئاگاداریان بکاتەوە.'),
                    style: const TextStyle(color: Colors.grey)),
                for (final u in staff)
                  SwitchListTile(
                    value: onIds.contains(u.uid),
                    title: Text(u.name),
                    subtitle: Text('${Catalog.nameOf(Catalog.staffRoles, u.staffRole)} · ${u.phone}'
                        '${dutyLabel(dutyDocs[u.uid]).isNotEmpty ? '\n${dutyLabel(dutyDocs[u.uid])}' : ''}'),
                    onChanged: (v) async {
                      try {
                        await ContactService.setOnDuty(u, v);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
                        }
                      }
                    },
                  ),
              ]);
            },
          );
        },
      ),
    );
  }
}

// ================================================================ ئاگاداری سووری سەرەوەی داشبۆرد
// بەڕێوەبەر/ئادمین: فریاکەوتنی چالاک. ستاف: ئەوانەی بۆ ئەو نێردراون.
class EmergencyBanner extends StatefulWidget {
  final Stream<QuerySnapshot<Map<String, dynamic>>> Function() create;
  final UserAccount? staff; // null = بەڕێوەبەر/ئادمین
  final String byName;
  final bool manager;
  const EmergencyBanner({super.key, required this.create, this.staff, this.byName = '', this.manager = false});

  @override
  State<EmergencyBanner> createState() => _EmergencyBannerState();
}

class _EmergencyBannerState extends State<EmergencyBanner> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = widget.create();
  final Set<String> _popped = {};

  void _popup(String id, Map<String, dynamic> e) {
    if (_popped.contains(id)) return;
    _popped.add(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFFFFEBEE),
          title: Row(children: [const Icon(Icons.emergency, color: _red, size: 30), const SizedBox(width: 8), Expanded(child: Text(tr('🚨 فریاکەوتن!')))]),
          content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: emergencyInfo(c, e))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('داخستن'))),
            // ستاف: «ئامادەم»؛ بەڕێوەبەر/ئادمین: کردنەوەی وردەکاری
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _red),
              onPressed: () async {
                Navigator.pop(c);
                final staff = widget.staff;
                if (staff == null) {
                  _open(id);
                  return;
                }
                try {
                  await ContactService.markReady(id, staff);
                } catch (err) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [err])), backgroundColor: Colors.red));
                }
              },
              child: Text(widget.staff == null ? tr('بینین') : tr('ئامادەم'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    });
  }

  void _open(String id) {
    if (widget.staff == null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => EmergencyDetailScreen(id: id, byName: widget.byName, manager: widget.manager)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        final staff = widget.staff;
        final docs = (snap.data?.docs ?? const []).where((d) {
          final s = d.data()['status'];
          if (staff != null) return s == 'alerted' || s == 'dispatched';
          return s == 'new' || s == 'alerted';
        }).toList();
        if (docs.isEmpty) return const SizedBox.shrink();
        for (final d in docs) {
          final s = d.data()['status'];
          final iAmReady = staff != null && ((d.data()['readyUids'] as List?) ?? const []).contains(staff.uid);
          if ((staff == null && s == 'new') || (staff != null && s == 'alerted' && !iAmReady)) _popup(d.id, d.data());
        }
        return Container(
          color: const Color(0xFFFFEBEE),
          padding: const EdgeInsets.all(8),
          child: Column(children: [
            for (final d in docs)
              Card(
                color: _red,
                child: ListTile(
                  leading: const Icon(Icons.emergency, color: Colors.white, size: 30),
                  title: Text(tr('🚨 فریاکەوتن: {0}', [d.data()['patientName'] ?? '']), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Text('${d.data()['patientPhone'] ?? ''} · ${_statusText((d.data()['status'] ?? '').toString())}',
                      style: const TextStyle(color: Colors.white70)),
                  trailing: staff == null
                      ? const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16)
                      : (((d.data()['readyUids'] as List?) ?? const []).contains(staff.uid)
                          ? Text(tr('✅ ئامادەیت'), style: const TextStyle(color: Colors.white))
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.white),
                              onPressed: () async {
                                try {
                                  await ContactService.markReady(d.id, staff);
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
                                  }
                                }
                              },
                              child: Text(tr('ئامادەم'), style: const TextStyle(color: _red, fontWeight: FontWeight.bold)),
                            )),
                  onTap: () => staff == null
                      ? _open(d.id)
                      : showDialog(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: Text(tr('🚨 فریاکەوتن')),
                            content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: emergencyInfo(c, d.data()))),
                            actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('داخستن')))],
                          ),
                        ),
                ),
              ),
          ]),
        );
      },
    );
  }
}

// ================================================================ ستاف: دوگمەی «ئەکتیڤ بوون» (خەفەر) بە کاتژمێر
// تەنها سەری کاتژمێرەکان؛ ١٢ و ٢٤ بە بۆڵد. بەڕێوەبەر دەبینێت و داواکارییان بۆ دەنێرێت.
class StaffDutyButton extends StatefulWidget {
  final UserAccount account;
  const StaffDutyButton({super.key, required this.account});

  @override
  State<StaffDutyButton> createState() => _StaffDutyButtonState();
}

class _StaffDutyButtonState extends State<StaffDutyButton> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _me = ContactService.onDuty.doc(widget.account.uid).snapshots();

  static String hourText(int h) => '${(h % 24).toString().padLeft(2, '0')}:00';

  // h: 1..24 ؛ 24 = نیوەشەو (00:00ی ڕۆژی دواتر)
  Widget _hourGrid(int? selected, ValueChanged<int> onPick) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var h = 1; h <= 24; h++)
          SizedBox(
            width: 62,
            child: ChoiceChip(
              padding: EdgeInsets.zero,
              label: Text(
                hourText(h),
                style: TextStyle(fontWeight: (h == 12 || h == 24) ? FontWeight.w900 : FontWeight.normal, fontSize: (h == 12 || h == 24) ? 14 : 12),
              ),
              selected: selected == h,
              selectedColor: const Color(0xFFB2F5EA),
              onSelected: (_) => onPick(h),
            ),
          ),
      ],
    );
  }

  Future<void> _open(Map<String, dynamic>? current) async {
    final now = DateTime.now();
    int? fromH = now.hour == 0 ? 24 : now.hour; // سەری کاتژمێری ئێستا
    int? untilH;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('ئەکتیڤ بوون (خەفەر)')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('لە کاتژمێر:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                _hourGrid(fromH, (h) => setD(() => fromH = h)),
                const SizedBox(height: 12),
                Text(tr('تا کاتژمێر:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                _hourGrid(untilH, (h) => setD(() => untilH = h)),
                const SizedBox(height: 8),
                Text(tr('ئەگەر کاتی کۆتایی لە کاتی دەستپێکردن کەمتر بێت، واتە ڕۆژی دواتر.'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
          actions: [
            if (current != null)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'off'),
                child: Text(tr('ناچالاک کردن'), style: const TextStyle(color: Colors.red)),
              ),
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              onPressed: fromH == null || untilH == null || untilH == fromH ? null : () => Navigator.pop(dialogContext, 'on'),
              child: Text(tr('ئەکتیڤ'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (result == 'off') {
        await ContactService.clearMyDuty(widget.account);
      } else {
        final today = DateTime(now.year, now.month, now.day);
        var from = today.add(Duration(hours: fromH!));
        // ئەگەر کاتژمێرەکە تێپەڕیوە (و هی ئێستا نییە) بۆ ڕۆژی دواتر
        if (from.add(const Duration(hours: 1)).isBefore(now)) from = from.add(const Duration(days: 1));
        var until = today.add(Duration(hours: untilH!));
        while (!until.isAfter(from)) {
          until = until.add(const Duration(days: 1));
        }
        await ContactService.setMyDuty(widget.account, from, until);
        messenger.showSnackBar(SnackBar(content: Text(tr('ئەکتیڤ بوویت ✓')), backgroundColor: Colors.green));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _me,
      builder: (context, snap) {
        final d = snap.data?.data();
        final active = d != null && ContactService.isDutyActive(d);
        final until = d?['until'];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: ActionChip(
            backgroundColor: active ? Colors.green : const Color(0xFF1A5455),
            side: BorderSide.none,
            avatar: Icon(active ? Icons.circle : Icons.circle_outlined, size: 14, color: Colors.white),
            label: Text(
              active
                  ? (until is Timestamp ? tr('ئەکتیڤ تا {0}', [hourText(until.toDate().hour)]) : tr('ئەکتیڤ'))
                  : (d != null ? tr('دواتر ئەکتیڤ') : tr('ئەکتیڤ بوون')),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
            onPressed: () => _open(d),
          ),
        );
      },
    );
  }
}

// نیشانەی بچووکی «🟢 ئەکتیڤە تا ...» بۆ بەڕێوەبەر
String dutyLabel(Map<String, dynamic>? d) {
  if (d == null || !ContactService.isDutyActive(d)) {
    final from = d?['from'];
    if (from is Timestamp && DateTime.now().isBefore(from.toDate())) {
      return tr('⏳ ئەکتیڤ دەبێت لە {0}', [AppStore.formatTimestamp(from)]);
    }
    return '';
  }
  final until = d['until'];
  return until is Timestamp ? tr('🟢 ئەکتیڤە تا {0}', [AppStore.formatTimestamp(until)]) : tr('🟢 ئەکتیڤە');
}

// ================================================================ بەڕێوەبەر: ئاگاداری «هیچ ستافێک ئەکتیڤ نییە» (دوای ١ کاتژمێر)
// لە ئەپی بەڕێوەبەردا کار دەکات (Spark: ڕاژەکار نییە). هەر خولەکێک دەپشکنێت.
class NoDutyBanner extends StatefulWidget {
  const NoDutyBanner({super.key});

  @override
  State<NoDutyBanner> createState() => _NoDutyBannerState();
}

class _NoDutyBannerState extends State<NoDutyBanner> {
  static const Duration grace = Duration(hours: 1);
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ContactService.streamOnDuty();
  final DateTime _watchingSince = DateTime.now();
  Timer? _tick;
  bool _popped = false;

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
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final docs = snap.data!.docs.map((d) => d.data()).toList();
        if (docs.any(ContactService.isDutyActive)) {
          _popped = false;
          return const SizedBox.shrink();
        }
        // کەی دوایین کەس ئەکتیڤ بوو؟ (ئەگەر نەزانرا: لە کاتی کردنەوەی ئەپەوە)
        final ended = docs.map((d) => d['until']).whereType<Timestamp>().map((t) => t.toDate()).where((t) => t.isBefore(DateTime.now())).toList()..sort();
        final noneSince = ended.isNotEmpty ? ended.last : _watchingSince;
        final gap = DateTime.now().difference(noneSince);
        if (gap < grace) return const SizedBox.shrink();
        if (!_popped) {
          _popped = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            showDialog(
              context: context,
              builder: (dc) => AlertDialog(
                title: Text(tr('⚠️ هیچ ستافێک ئەکتیڤ نییە')),
                content: Text(tr('ماوەی زیاتر لە ١ کاتژمێرە هیچ ستافێک وەک خەفەر ئەکتیڤ نییە. لەوانەیە پەرستاری خەفەر بیری چووبێت.')),
                actions: [TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('باشە')))],
              ),
            );
          });
        }
        return Material(
          color: Colors.orange.shade700,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnDutyScreen())),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                const Icon(Icons.person_off, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(tr('⚠️ هیچ ستافێک ئەکتیڤ نییە (ماوەی {0} کاتژمێر)', [gap.inHours]),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const Icon(Icons.chevron_left, color: Colors.white),
              ]),
            ),
          ),
        );
      },
    );
  }
}
