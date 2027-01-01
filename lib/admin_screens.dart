// admin_screens.dart
// شاشەکانی بەشی ئادمین:
//   AdminSectionScreen   — بەڕێوەبەر: هەموو ئادمینەکان + «زیادکردنی ئادمین»
//   AdminDetailScreen    — بەڕێوەبەر: دەسەڵاتەکان، ڕەزامەندی، گۆڕینی کۆد، ڕاگرتنی هەموو
//   showAdminRegisterDialog — ئادمین خۆی تۆمار دەکات (ناوی سیانی + مۆبایل + پاسۆرد + کۆد)
//   AdminGate            — داشبۆردی ئادمین؛ هەر ٢٤ کاتژمێر کۆد دووبارە دەنووسرێتەوە
//   OnlineStaffScreen    — بەڕێوەبەر: کێ لە خەتە
//   AddPatientScreen     — زیادکردنی نەخۆش (بە تەلەفۆن) + ناردنی داواکاری بۆی

import 'vip_screens.dart';
import 'vip_service.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart' show Firebase;
import 'package:flutter/material.dart';
import 'ui_theme.dart';

import 'admin_service.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'firebase_options.dart';
import 'firebase_service.dart';
import 'main.dart';
import 'manager_dashboard_screen.dart';
import 'tr.dart';

const Color _teal = VC.teal;

void _snack(BuildContext context, String t, [Color c = VC.green]) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

bool _isFullName(String n) => AppStore.normalizeName(n).split(' ').where((w) => w.isNotEmpty).length >= 3;
bool _isCode(String c) => RegExp(r'^\d{6,12}$').hasMatch(AppStore.normalizeDigits(c.trim()));

// ================================================================ بەڕێوەبەر: بەشی ئادمین
class AdminSectionScreen extends StatefulWidget {
  const AdminSectionScreen({super.key});

  @override
  State<AdminSectionScreen> createState() => _AdminSectionScreenState();
}

class _AdminSectionScreenState extends State<AdminSectionScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _invites = AdminService.streamInvites();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _admins = AdminService.streamAdminUsers();

  Future<void> _add() async {
    final name = TextEditingController(), phone = TextEditingController(), code = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('زیادکردنی ئادمین')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: InputDecoration(labelText: tr('ناوی سیانی'), border: const OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: tr('ژمارەی مۆبایل'), hintText: '0770xxxxxxx', border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: code,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: tr('کۆدی ئادمین (٦ تا ١٢ ژمارە)'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              Text(tr('دوای پاشەکەوتکردن، بە ئادمینەکە بڵێ بە هەمان ناو، مۆبایل و کۆد لە ئەپەکەدا خۆی تۆمار بکات.'),
                  style: const TextStyle(fontSize: 12, color: VC.muted)),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: VC.red))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: () {
                if (!_isFullName(name.text)) return setD(() => error = tr('ناوی سیانی بنووسە'));
                if (!AppStore.isValidPhone(phone.text)) return setD(() => error = tr('ژمارەی مۆبایل هەڵەیە'));
                if (!_isCode(code.text)) return setD(() => error = tr('کۆد دەبێت ٦ تا ١٢ ژمارە بێت'));
                Navigator.pop(dc, true);
              },
              child: Text(tr('پاشەکەوتکردن'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AdminService.addInvite(name.text, phone.text, code.text);
      if (mounted) _snack(context, tr('ئادمین زیاد کرا ✓ ئێستا با خۆی تۆمار بکات.'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: VAppBar(title: Text(tr('بەشی ئادمین')), centerTitle: true),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _teal,
        onPressed: _add,
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: Text(tr('زیادکردنی ئادمین'), style: const TextStyle(color: Colors.white)),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _invites,
        builder: (context, invSnap) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _admins,
          builder: (context, snap) {
            if (snap.hasError || invSnap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error ?? invSnap.error])));
            if (!snap.hasData || !invSnap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
            final users = {
              for (final d in snap.data!.docs)
                if (d.data()['role'] == 'staff') d.data()['phone'].toString(): UserAccount.fromMap(d.id, d.data()),
            };
            final invites = {for (final d in invSnap.data!.docs) d.id: d.data()};
            final phones = {...invites.keys, ...users.keys}.toList()..sort();
            if (phones.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(tr('هیچ ئادمینێک نییە. لە «زیادکردنی ئادمین» دەست پێ بکە.'), textAlign: TextAlign.center, style: const TextStyle(color: VC.muted)),
                ),
              );
            }
            return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
              for (final p in phones) _tile(p, invites[p], users[p]),
            ]);
          },
        ),
      ),
    );
  }

  Widget _tile(String phone, Map<String, dynamic>? inv, UserAccount? u) {
    final name = u?.name ?? (inv?['name'] ?? '').toString();
    final String status;
    final Color color;
    if (u == null) {
      status = tr('⏳ چاوەڕێی تۆمارکردنی ئادمینەکە');
      color = VC.orange;
    } else if (u.blocked) {
      status = tr('⛔ بلۆک کراوە');
      color = VC.red;
    } else if (u.status == 'pending') {
      status = tr('🆕 تۆماری کرد — دەسەڵاتەکانی دیاری بکە و ڕەزامەندی بدە');
      color = VC.blue;
    } else if (u.status == 'approved') {
      status = tr('✅ چالاک');
      color = VC.green;
    } else {
      status = tr('ڕەتکراوە');
      color = VC.muted;
    }
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.15), child: Icon(Icons.admin_panel_settings, color: color)),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('$phone\n$status'),
        isThreeLine: true,
        trailing: u == null
            ? IconButton(
                icon: const Icon(Icons.delete_outline, color: VC.red),
                tooltip: tr('سڕینەوە'),
                onPressed: () async {
                  try {
                    await AdminService.deleteInvite(phone, name);
                  } catch (e) {
                    if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
                  }
                },
              )
            : const Icon(Icons.chevron_left),
        onTap: u == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminDetailScreen(user: u))),
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر: دەسەڵاتەکانی یەک ئادمین
class AdminDetailScreen extends StatefulWidget {
  final UserAccount user;
  const AdminDetailScreen({super.key, required this.user});

  @override
  State<AdminDetailScreen> createState() => _AdminDetailScreenState();
}

class _AdminDetailScreenState extends State<AdminDetailScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _perms = FirebaseService.streamPermissions(widget.user.uid);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _session = AdminService.streamSession(widget.user.uid);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _me = FirebaseService.users.doc(widget.user.uid).snapshots();
  final Set<String> _pick = {}; // بۆ ئادمینی نوێ (پێش ڕەزامەندی)
  bool _busy = false;

  Future<void> _run(Future<void> Function() f, String ok) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) _snack(context, ok);
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _changeCode(UserAccount u) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('گۆڕینی کۆدی {0}', [u.name])),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: c,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: tr('کۆدی نوێ (٦ تا ١٢ ژمارە)'), border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          Text(tr('ئادمین دەستبەجێ دەردەچێت و دەبێت کۆدە نوێیەکە بنووسێت.'), style: const TextStyle(fontSize: 12, color: VC.muted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: () => Navigator.pop(dc, _isCode(c.text)),
            child: Text(tr('پاشەکەوتکردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(() => AdminService.changeCode(u, c.text), tr('کۆدی ئادمین پاشەکەوت کرا ✓'));
    } else if (ok == false && mounted) {
      _snack(context, tr('کۆد دەبێت ٦ تا ١٢ ژمارە بێت'), VC.orange);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: VAppBar(title: Text(widget.user.name), centerTitle: true),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _me,
        builder: (context, meSnap) {
          final u = meSnap.data?.data() != null ? UserAccount.fromMap(widget.user.uid, meSnap.data!.data()!) : widget.user;
          final pending = u.status == 'pending';
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _perms,
            builder: (context, permSnap) {
              final on = ((permSnap.data?.data()?['on'] as List?) ?? const []).map((e) => e.toString()).toSet();
              final selected = pending ? _pick : on;
              return ListView(padding: const EdgeInsets.all(12), children: [
                Card(
                  color: VC.bg,
                  child: ListTile(
                    leading: vIcon(Icons.badge, VC.blue),
                    title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: _session,
                      builder: (context, s) {
                        final until = AdminService.sessionUntil(s.data?.data());
                        final inNow = until != null && DateTime.now().isBefore(until);
                        return Text('${u.phone}\n${pending ? tr('🆕 چاوەڕێی ڕەزامەندی تۆیە') : inNow ? tr('🔓 لە ژوورەوەیە تا {0}', [AppStore.formatDate(until)]) : tr('🔒 لە ژوورەوە نییە (کۆد نەنووسراوە)')}');
                      },
                    ),
                    isThreeLine: true,
                  ),
                ),
                const SizedBox(height: 6),
                Text(pending ? tr('دەسەڵاتەکانی ئەم ئادمینە هەڵبژێرە، پاشان ڕەزامەندی بدە:') : tr('دەسەڵاتەکان (دەستبەجێ پاشەکەوت دەبن):'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                for (final p in AdminPerm.all)
                  SwitchListTile(
                    activeThumbColor: _teal,
                    value: selected.contains(p.$1),
                    title: Text(p.$2),
                    subtitle: Text(p.$3, style: const TextStyle(fontSize: 12)),
                    onChanged: _busy
                        ? null
                        : (v) {
                            if (pending) {
                              setState(() => v ? _pick.add(p.$1) : _pick.remove(p.$1));
                            } else {
                              final next = {...on};
                              v ? next.add(p.$1) : next.remove(p.$1);
                              _run(() => AdminService.setPerms(u.uid, u.name, next.toList()), tr('پاشەکەوت کرا ✓'));
                            }
                          },
                  ),
                const SizedBox(height: 10),
                if (pending) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: VC.green, padding: const EdgeInsets.all(14)),
                    onPressed: _busy ? null : () => _run(() => AdminService.approveAdmin(u, _pick.toList()), tr('ئادمین پەسەند کرا ✓')),
                    icon: const Icon(Icons.verified, color: Colors.white),
                    label: Text(tr('ڕەزامەندی و چالاککردن'), style: const TextStyle(color: Colors.white)),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _run(() => FirebaseService.rejectStaff(u.uid, u.name), tr('داواکارییەکەی {0} ڕەتکرایەوە ✕', [u.name])),
                    icon: const Icon(Icons.close, color: VC.red),
                    label: Text(tr('ڕەتکردنەوە'), style: const TextStyle(color: VC.red)),
                  ),
                ] else ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: VC.red, padding: const EdgeInsets.all(14)),
                    onPressed: _busy || on.isEmpty ? null : () => _run(() => AdminService.setPerms(u.uid, u.name, const []), tr('هەموو دەسەڵاتەکان ڕاگیران ⛔')),
                    icon: const Icon(Icons.block, color: Colors.white),
                    label: Text(tr('⛔ ڕاگرتنی هەموو دەسەڵاتەکان'), style: const TextStyle(color: Colors.white)),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _changeCode(u),
                    icon: const Icon(Icons.password, color: _teal),
                    label: Text(tr('گۆڕینی کۆدی ئادمین'), style: const TextStyle(color: _teal)),
                  ),
                ],
              ]);
            },
          );
        },
      ),
    );
  }
}

// ================================================================ ئادمین خۆی تۆمار دەکات
Future<void> showAdminRegisterDialog(BuildContext context) async {
  final name = TextEditingController(), phone = TextEditingController(), pass = TextEditingController(),
      pass2 = TextEditingController(), code = TextEditingController();
  String? error;
  bool loading = false;
  final done = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dc) => StatefulBuilder(
      builder: (context, setD) => AlertDialog(
        title: Text(tr('تۆمارکردنی ئادمینی نوێ')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('هەمان ناوی سیانی، مۆبایل و کۆد بنووسە کە بەڕێوەبەر بۆی نووسیویت.'), style: const TextStyle(fontSize: 12, color: VC.muted)),
            const SizedBox(height: 10),
            TextField(controller: name, decoration: InputDecoration(labelText: tr('ناوی سیانی'), border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: tr('ژمارەی مۆبایل'), hintText: '0770xxxxxxx', border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(controller: pass, obscureText: true, decoration: InputDecoration(labelText: tr('پاسۆرد'), border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: pass2, obscureText: true, decoration: InputDecoration(labelText: tr('دووبارە پاسۆرد'), border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(
              controller: code,
              obscureText: true,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: tr('کۆدی ئادمین'), border: const OutlineInputBorder()),
            ),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: VC.red))),
          ]),
        ),
        actions: [
          TextButton(onPressed: loading ? null : () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: loading
                ? null
                : () async {
                    if (!_isFullName(name.text)) return setD(() => error = tr('ناوی سیانی بنووسە'));
                    if (!AppStore.isValidPhone(phone.text)) return setD(() => error = tr('ژمارەی مۆبایل هەڵەیە'));
                    if (!AppStore.isValidPassword(pass.text)) return setD(() => error = AppLocalization.get('password_rules'));
                    if (pass.text != pass2.text) return setD(() => error = tr('دوو پاسۆردەکە وەک یەک نین'));
                    if (!_isCode(code.text)) return setD(() => error = tr('کۆد دەبێت ٦ تا ١٢ ژمارە بێت'));
                    setD(() {
                      loading = true;
                      error = null;
                    });
                    final o = await FirebaseService.registerAdmin(name.text, phone.text, pass.text, code.text);
                    if (!dc.mounted) return;
                    if (o.result == AuthResult.ok) return Navigator.pop(dc, true);
                    setD(() {
                      loading = false;
                      error = o.result == AuthResult.wrongAdminCode
                          ? tr('ناو، مۆبایل یان کۆد وەک ئەوە نییە کە بەڕێوەبەر نووسیویەتی.')
                          : o.result == AuthResult.phoneExists
                              ? tr('ئەم ژمارەیە پێشتر تۆمار کراوە.')
                              : '${tr('هەڵە')}: ${o.message ?? o.result.name}';
                    });
                  },
            child: loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text(tr('تۆمارکردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
  if (done == true && context.mounted) {
    await showDialog(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('داواکارییەکەت نێردرا ✓')),
        content: Text(tr('چاوەڕێ بکە تا بەڕێوەبەر دەسەڵاتەکانت دیاری دەکات و ڕەزامەندی دەدات، پاشان لە دوگمەی «ئادمین»ەوە بچۆ ژوورەوە.')),
        actions: [TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('باشە')))],
      ),
    );
  }
}

// ================================================================ داشبۆردی ئادمین (دەسەڵات + ٢٤ کاتژمێر)
class AdminGate extends StatefulWidget {
  final UserAccount account;
  const AdminGate({super.key, required this.account});

  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _perms = FirebaseService.streamPermissions(widget.account.uid);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _session = AdminService.streamSession(widget.account.uid);
  final _code = TextEditingController();
  Timer? _tick;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    AdminMode.name = widget.account.name;
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    AdminMode.perms = null;
    super.dispose();
  }

  Future<void> _renew() async {
    if (!_isCode(_code.text)) return setState(() => _error = tr('کۆد دەبێت ٦ تا ١٢ ژمارە بێت'));
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AdminService.renewSession(widget.account.uid, _code.text);
      _code.clear();
    } on FirebaseException catch (e) {
      _error = e.code == 'permission-denied' ? AppLocalization.get('admin_code_error') : tr('هەڵە: {0}', [e.message]);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _logout() async {
    await FirebaseService.signOut();
    AdminService.stopPresence();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeScreen()), (route) => false);
  }

  Widget _codeScreen(bool expired) => Scaffold(
        appBar: VAppBar(title: Text(widget.account.name), centerTitle: true),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.lock_clock, size: 64, color: _teal),
                const SizedBox(height: 12),
                Text(expired ? tr('⏱ ٢٤ کاتژمێرەکەت تەواو بوو') : tr('🔒 کۆدەکەت گۆڕدرا یان بەسەرچوو'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(tr('بۆ بەردەوامبوون، کۆدی ئادمین دووبارە بنووسە.'), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextField(
                  controller: _code,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: AppLocalization.get('admin_code_label'), border: const OutlineInputBorder(), errorText: _error),
                  onSubmitted: (_) => _loading ? null : _renew(),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _teal, padding: const EdgeInsets.all(14)),
                    onPressed: _loading ? null : _renew,
                    child: _loading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text(tr('بەردەوامبوون'), style: const TextStyle(color: Colors.white)),
                  ),
                ),
                TextButton(onPressed: _logout, child: Text(tr('دەرچوون'), style: const TextStyle(color: VC.red))),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _session,
      builder: (context, sSnap) {
        if (!sSnap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator(color: _teal)));
        final until = AdminService.sessionUntil(sSnap.data!.data());
        if (until == null || !DateTime.now().isBefore(until)) return _codeScreen(until != null);
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _perms,
          builder: (context, pSnap) {
            if (!pSnap.hasData && !pSnap.hasError) return const Scaffold(body: Center(child: CircularProgressIndicator(color: _teal)));
            final on = ((pSnap.data?.data()?['on'] as List?) ?? const []).map((e) => e.toString()).toSet();
            AdminMode.perms = on;
            final key = (on.toList()..sort()).join(',');
            return ManagerDashboardScreen(key: ValueKey('admin:$key'), admin: widget.account, onLogout: _logout);
          },
        );
      },
    );
  }
}

// ================================================================ بەڕێوەبەر: کێ لە خەتە
class OnlineStaffScreen extends StatefulWidget {
  const OnlineStaffScreen({super.key});

  @override
  State<OnlineStaffScreen> createState() => _OnlineStaffScreenState();
}

class _OnlineStaffScreenState extends State<OnlineStaffScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _users = FirebaseService.users.where('role', isEqualTo: 'staff').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _presence = AdminService.streamPresence();
  Timer? _tick;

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
    return Scaffold(
      appBar: VAppBar(title: Text(tr('کێ لە خەتە')), centerTitle: true),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _presence,
        builder: (context, pSnap) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _users,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
            final seen = {for (final d in pSnap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) d.id: d.data()['lastSeen']};
            final staff = snap.data!.docs
                .map((d) => UserAccount.fromMap(d.id, d.data()))
                .where((u) => u.status == 'approved' && !u.blocked && !u.deleted && !u.archived)
                .toList()
              ..sort((a, b) {
                final x = (AdminService.isOnline(seen[b.uid]) ? 1 : 0).compareTo(AdminService.isOnline(seen[a.uid]) ? 1 : 0);
                if (x != 0) return x;
                final ta = seen[a.uid], tb = seen[b.uid];
                return (tb is Timestamp ? tb.millisecondsSinceEpoch : 0).compareTo(ta is Timestamp ? ta.millisecondsSinceEpoch : 0);
              });
            final onlineCount = staff.where((u) => AdminService.isOnline(seen[u.uid])).length;
            return ListView(padding: const EdgeInsets.all(12), children: [
              Text(tr('🟢 {0} لە خەتن · کۆی ستاف: {1}', [onlineCount, staff.length]), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(tr('تەنها تۆ ئەمە دەبینیت. ئەپی ستاف هەر ٥ خولەک جارێک نوێ دەکرێتەوە.'), style: const TextStyle(fontSize: 12, color: VC.muted)),
              const SizedBox(height: 8),
              for (final u in staff)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.circle, size: 16, color: AdminService.isOnline(seen[u.uid]) ? VC.green : VC.lineDark),
                    title: Text(u.name),
                    subtitle: Text('${Catalog.nameOf(Catalog.staffRoles, u.staffRole)} · '
                        '${AdminService.isOnline(seen[u.uid]) ? tr('لە خەتە') : '${tr('لە خەت نییە')} · ${AdminService.lastSeenText(seen[u.uid])}'}'),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

// ================================================================ زیادکردنی نەخۆش (بەڕێوەبەر یان ئادمینی ڕێگەپێدراو)
class AddPatientScreen extends StatefulWidget {
  const AddPatientScreen({super.key});

  @override
  State<AddPatientScreen> createState() => _AddPatientScreenState();
}

class _AddPatientScreenState extends State<AddPatientScreen> {
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _address = TextEditingController();
  final _pass = TextEditingController();
  final _location = TextEditingController();
  UserAccount? _patient; // دۆزرایەوە یان دروستکرا
  bool _searched = false;
  bool _busy = false;
  final Set<String> _services = {};
  int _dayOffset = 0;
  int? _hour;

  @override
  void dispose() {
    for (final c in [_phone, _name, _age, _address, _pass, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _search() async {
    if (!AppStore.isValidPhone(_phone.text)) return _snack(context, tr('ژمارەی مۆبایل هەڵەیە'), VC.red);
    setState(() => _busy = true);
    try {
      final p = AppStore.canonicalPhone(_phone.text);
      final q = await FirebaseService.users.where('role', isEqualTo: 'patient').where('phone', isEqualTo: p).get();
      final found = q.docs.map((d) => UserAccount.fromMap(d.id, d.data())).where((u) => !u.deleted).toList();
      setState(() {
        _searched = true;
        _patient = found.isEmpty ? null : found.first;
        if (_patient != null) _location.text = _patient!.address;
      });
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  // ئەکاونتی نەخۆش لە ئەپێکی یاریدەدەری جیادا دروست دەکرێت، بۆ ئەوەی بەڕێوەبەر/ئادمین لە ئەکاونتی خۆی دەرنەچێت
  Future<void> _create() async {
    if (!_isFullName(_name.text)) return _snack(context, tr('ناوی سیانی بنووسە'), VC.red);
    if (!AppStore.isValidPassword(_pass.text)) return _snack(context, AppLocalization.get('password_rules'), VC.red);
    setState(() => _busy = true);
    final phone = AppStore.canonicalPhone(_phone.text);
    try {
      if (await FirebaseService.isBlocked(phone, '')) throw tr('ئەم ژمارەیە بلۆک کراوە');
      final app = Firebase.apps.where((a) => a.name == 'vitarinHelper').firstOrNull ??
          await Firebase.initializeApp(name: 'vitarinHelper', options: DefaultFirebaseOptions.currentPlatform);
      final auth = FirebaseAuth.instanceFor(app: app);
      final db = FirebaseFirestore.instanceFor(app: app);
      final UserCredential cred;
      try {
        cred = await auth.createUserWithEmailAndPassword(email: await FirebaseService.authEmailForPhone(phone), password: _pass.text);
      } on FirebaseAuthException catch (e) {
        throw e.code == 'email-already-in-use' ? tr('ئەم ژمارەیە پێشتر تۆمار کراوە.') : (e.message ?? e.code);
      }
      final draft = UserAccount(
        uid: cred.user!.uid,
        name: AppStore.normalizeName(_name.text),
        phone: phone,
        role: 'patient',
        age: AppStore.normalizeDigits(_age.text.trim()),
        address: _address.text.trim(),
      );
      try {
        await db.collection('users').doc(draft.uid).set({
          ...draft.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
          'addedByUid': FirebaseService.currentUid ?? '',
          'addedByName': AdminMode.isAdmin ? AdminMode.name : tr('بەڕێوەبەر'),
        });
      } catch (e) {
        await cred.user!.delete();
        rethrow;
      } finally {
        await auth.signOut();
      }
      await FirebaseService.activity('تۆمارکردنی نەخۆش (بە تەلەفۆن)', '${draft.name} ($phone)');
      setState(() {
        _patient = draft;
        _location.text = draft.address;
      });
      if (mounted) _snack(context, tr('نەخۆش تۆمار کرا ✓ مۆبایل و پاسۆردەکەی پێ بڵێ.'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sendRequest() async {
    final p = _patient!;
    if (_services.isEmpty) return _snack(context, tr('لانیکەم یەک خزمەتگوزاری هەڵبژێرە'), VC.red);
    if (_location.text.trim().isEmpty) return _snack(context, tr('شوێن بنووسە'), VC.red);
    setState(() => _busy = true);
    try {
      final items = Catalog.active(Catalog.treatments).where((i) => _services.contains(i.id)).toList();
      final now = DateTime.now();
      await FirebaseService.createCase(
        patient: p,
        type: 'treatment',
        services: items.map((i) => i.nameKu).toList(),
        serviceIds: items.map((i) => i.id).toList(),
        location: _location.text.trim(),
        requestedDate: DateTime(now.year, now.month, now.day).add(Duration(days: _dayOffset)),
        requestedHour: _hour,
      );
      if (!mounted) return;
      _snack(context, tr('داواکارییەکە نێردرا ✓ لە «فایلی سەردانەکان» دەردەکەوێت.'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  // داواکاری VIP (پەرستاری چاودێری) بۆ نەخۆش، دوای پەیوەندی تەلەفۆنی
  Future<void> _sendVip() async {
    final p = _patient!;
    if (_location.text.trim().isEmpty) return _snack(context, tr('شوێن بنووسە'), VC.red);
    final draft = VipDraft();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          contentPadding: const EdgeInsets.all(8),
          content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: VipRequestFields(draft: draft, onChanged: () => setD(() {})))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              onPressed: () {
                final err = draft.error();
                if (err != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                  return;
                }
                Navigator.pop(dc, true);
              },
              child: Text(tr('ناردن')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await FirebaseService.createCase(
        patient: p,
        type: VipService.type,
        services: const [VipService.serviceName],
        location: _location.text.trim(),
        requestedDate: VipService.ts(draft.toMap()['startDay']),
        requestedHour: draft.startHour,
        vipRequest: draft.toMap(),
      );
      if (!mounted) return;
      _snack(context, tr('داواکارییەکە نێردرا ✓ لە «فایلی سەردانەکان» دەردەکەوێت.'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
    if (mounted) setState(() => _busy = false);
  }

  InputDecoration _dec(String l) => InputDecoration(labelText: l, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) {
    final p = _patient;
    return Scaffold(
      appBar: VAppBar(title: Text(tr('زیادکردنی نەخۆش')), centerTitle: true),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          Text(tr('١. ژمارەی مۆبایلی نەخۆش'), style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _phone,
                enabled: p == null,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: _dec(tr('ژمارەی مۆبایل')),
                onChanged: (_) => setState(() => _searched = false),
              ),
            ),
            const SizedBox(width: 8),
            if (p == null) ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _teal), onPressed: _search, child: Text(tr('گەڕان'), style: const TextStyle(color: Colors.white))),
          ]),
          if (p != null)
            Card(
              color: VC.tealSoft,
              child: ListTile(
                leading: vIcon(Icons.person, VC.blue),
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${p.phone}${p.age.isNotEmpty ? ' · ${tr('تەمەن: {0}', [p.age])}' : ''}${p.blocked ? ' · ${tr('بلۆک کراوە')}' : ''}'),
              ),
            ),
          if (_searched && p == null) ...[
            const SizedBox(height: 12),
            Text(tr('ئەم ژمارەیە تۆمار نەکراوە. ٢. تۆمارکردنی نەخۆش:'), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(controller: _name, decoration: _dec(tr('ناوی سیانی'))),
            const SizedBox(height: 8),
            TextField(controller: _age, keyboardType: TextInputType.number, decoration: _dec(tr('تەمەن'))),
            const SizedBox(height: 8),
            TextField(controller: _address, decoration: _dec(tr('شوێن (ناونیشان)'))),
            const SizedBox(height: 8),
            TextField(controller: _pass, decoration: _dec(tr('پاسۆرد بۆ نەخۆش (پێی دەڵێیت)'))),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _teal, padding: const EdgeInsets.all(14)),
              onPressed: _create,
              icon: const Icon(Icons.person_add, color: Colors.white),
              label: Text(tr('تۆمارکردنی نەخۆش'), style: const TextStyle(color: Colors.white)),
            ),
          ],
          if (p != null && !p.blocked) ...[
            const SizedBox(height: 16),
            Text(tr('٣. ناردنی داواکاری بۆی'), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final i in Catalog.active(Catalog.treatments))
                FilterChip(
                  label: Text(i.name()),
                  selected: _services.contains(i.id),
                  selectedColor: VC.tealSoft,
                  onSelected: (v) => setState(() => v ? _services.add(i.id) : _services.remove(i.id)),
                ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [
              for (final d in [0, 1, 2])
                ChoiceChip(
                  label: Text(d == 0 ? tr('ئەمڕۆ') : d == 1 ? tr('سبەی') : tr('دووسبەی')),
                  selected: _dayOffset == d,
                  onSelected: (_) => setState(() => _dayOffset = d),
                ),
            ]),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              initialValue: _hour,
              decoration: _dec(tr('کاتژمێر (ئارەزوومەندانە)')),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text(tr('هەر کاتێک'))),
                for (var h = 0; h < 24; h++) DropdownMenuItem<int?>(value: h, child: Text('${h.toString().padLeft(2, '0')}:00')),
              ],
              onChanged: (v) => setState(() => _hour = v),
            ),
            const SizedBox(height: 8),
            TextField(controller: _location, decoration: _dec(tr('شوێن'))),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: VC.green, padding: const EdgeInsets.all(14)),
              onPressed: _sendRequest,
              icon: const Icon(Icons.send, color: Colors.white),
              label: Text(tr('ناردنی داواکاری'), style: const TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB8860B), padding: const EdgeInsets.all(14)),
              onPressed: _sendVip,
              icon: const Icon(Icons.workspace_premium),
              label: Text(tr('داواکاری پەرستاری چاودێری VIP')),
            ),
          ],
          if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: _teal))),
        ]),
      ),
    );
  }
}
