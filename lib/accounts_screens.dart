// accounts_screens.dart
//   MyAccountScreen     — ستاف: «حسابی من» (سەردان، پارەی لای من، ڕادەستکردن، حەق، پسوولەی مووچە)
//                         ئادمین (canCash): پارەی وەرگیراو لە ستاف و ڕادەستکردن بە بەڕێوەبەر
//   AccountsScreen      — بەڕێوەبەر: ستاف · ڕادەستکردن · خەرجی · ڕاپۆرت
//   StaffAccountScreen  — بەڕێوەبەر: حسابی کەسێک (وەرگرتنی پارە، ڕێژە، داشکاندن، پاداشت/بڕین، مووچە)

import 'vip_service.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'accounts_service.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'lab_screens.dart';
import 'manager_delete.dart';
import 'manager_edit.dart';
import 'tr.dart';

const Color _teal = VC.teal;
const Color _green = VC.green;

String _m(num v) => tr('{0} د', [v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')]);

void _snack(BuildContext context, String t, [Color c = VC.green]) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

String _monthLabel(String key) {
  final s = monthStart(key);
  return '${s.year}/${s.month}';
}

Widget _stat(String label, String value, Color color) => Expanded(
  child: Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: color),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
        ],
      ),
    ),
  ),
);

Widget _row(String a, String b, {Color? color, bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(
    children: [
      Expanded(child: Text(a)),
      Text(
        b,
        style: TextStyle(color: color, fontWeight: bold ? FontWeight.bold : null),
      ),
    ],
  ),
);

Future<num?> _askNumber(BuildContext context, String title, {String label = '', String initial = ''}) async {
  final c = TextEditingController(text: initial);
  final ok = await showDialog<bool>(
    context: context,
    builder: (dc) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            TextField(
              controller: c,
              keyboardType: TextInputType.number,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: label.isEmpty ? null : label,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
        ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوت'))),
      ],
    ),
  );
  if (ok != true) return null;
  return num.tryParse(AppStore.normalizeDigits(c.text.trim()));
}

Future<bool> _confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _green),
            onPressed: () => Navigator.pop(dc, true),
            child: Text(tr('بەڵێ'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ) ==
    true;

Future<void> _downloadCsv(String name, List<List<Object?>> rows) async {
  final uri = Uri.dataFromString(AccountsService.csv(rows), mimeType: 'text/csv', encoding: utf8);
  await launchUrl(uri, webOnlyWindowName: name);
}

// بەڕێوەبەر: دوای وەرگرتنی پارە، بەشی ستافەکە ڕاستەوخۆ دەدرێت ← لە خەرجییەکاندا تۆمار دەبێت
Future<void> payShareDialog(BuildContext context, String uid, String name, num share) async {
  final c = TextEditingController(text: share.toStringAsFixed(0));
  final ok = await showDialog<bool>(
    context: context,
    builder: (dc) => AlertDialog(
      title: Text(tr('پێدانی بەشی ستاف')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr('بەشی {0} ئێستا دەدەیتێ؟ لە خەرجییەکاندا تۆمار دەکرێت.', [name])),
          const SizedBox(height: 8),
          TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr('بڕ (دینار)'), border: const OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('دواتر'))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _green),
          onPressed: () => Navigator.pop(dc, true),
          child: Text(tr('پێدرا'), style: const TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
  if (ok != true) return;
  final v = num.tryParse(AppStore.normalizeDigits(c.text.trim())) ?? 0;
  try {
    await AccountsService.recordStaffPay(uid: uid, name: name, amount: v, forMonth: AccountsService.handoverMonth(), note: 'لە کاتی ڕادەستکردن');
    if (context.mounted) _snack(context, tr('تۆمار کرا لە خەرجییەکان ✓'));
  } catch (e) {
    if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
  }
}

// ================================================================ «حسابی من» (ستاف یان ئادمین)
class MyAccountScreen extends StatefulWidget {
  final UserAccount account;
  final bool admin;
  const MyAccountScreen({super.key, required this.account, this.admin = false});

  @override
  State<MyAccountScreen> createState() => _MyAccountScreenState();
}

class _MyAccountScreenState extends State<MyAccountScreen> {
  late Future<_MyData> _future = _load();

  Future<_MyData> _load() async {
    final uid = widget.account.uid;
    final d = _MyData();
    d.outMoves = await AccountsService.movesFrom(uid);
    if (widget.admin) {
      d.inMoves = await AccountsService.movesTo(uid);
      d.balance = AccountsService.adminBalance(d.inMoves, d.outMoves);
    } else {
      d.pays = await AccountsService.paymentsOfStaff(uid);
      d.balance = AccountsService.staffBalance(d.pays, d.outMoves);
      d.percent = await AccountsService.percentOf(uid, widget.account.staffRole);
      d.adjust = await AccountsService.adjustmentsOf(uid);
      try {
        d.vipWork = await VipService.workOfStaff(uid);
      } catch (_) {}
      d.payroll = await AccountsService.payrollOf(uid)
        ..sort((a, b) => (b['month'] ?? '').toString().compareTo((a['month'] ?? '').toString()));
    }
    d.pending = AccountsService.sumMoves(d.outMoves, status: 'requested');
    return d;
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _handover(_MyData d) async {
    final amount = d.balance - d.pending;
    if (amount <= 0) {
      _snack(context, d.pending > 0 ? tr('داواکارییەکەت چاوەڕێی وەرگرتنە') : tr('هیچ پارەیەک لات نییە'), VC.orange);
      return;
    }
    var list = await AccountsService.cashReceivers();
    if (widget.admin) list = list.where((r) => r['uid'] == AccountsService.managerId).toList();
    if (!mounted) return;
    final to = list.length == 1
        ? list.first
        : await showDialog<Map<String, String>>(
            context: context,
            builder: (dc) => SimpleDialog(
              title: Text(tr('پارەکە دەدەیت بە کێ؟')),
              children: [
                for (final r in list)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(dc, r),
                    child: Text(r['uid'] == AccountsService.managerId ? tr('بەڕێوەبەر') : tr('ئادمین: {0}', [r['name']])),
                  ),
              ],
            ),
          );
    if (to == null || !mounted) return;
    final toName = to['uid'] == AccountsService.managerId ? tr('بەڕێوەبەر') : to['name']!;
    if (!await _confirm(context, tr('ڕادەستکردنی پارە'), tr('هەموو پارەکەت ({0}) ڕادەستی {1} دەکەیت؟', [_m(amount), toName]))) return;
    try {
      await AccountsService.requestHandover(
        fromUid: widget.account.uid,
        fromName: widget.account.name,
        fromKind: widget.admin ? 'admin' : 'staff',
        to: to,
        amount: amount,
      );
      if (mounted) _snack(context, tr('نێردرا ✓ کاتێک وەریگرت، حسابەکەت سفر دەبێتەوە.'));
      _reload();
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: VAppBar(
        title: Text(tr('حسابی من')),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _reload)],
      ),
      body: FutureBuilder<_MyData>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final d = snap.data!;
          final now = DateTime.now();
          final key = monthKey(now);
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // سەری مانگ: بیرخستنەوەی ڕادەستکردن
              if (d.balance - d.pending > 0 && now.day <= 7)
                Card(
                  color: VC.orangeSoft,
                  child: ListTile(
                    leading: vIcon(Icons.notifications_active, VC.orange),
                    title: Text(tr('سەری مانگە: تکایە هەموو پارەکەت ڕادەست بکە.')),
                  ),
                ),
              Card(
                color: _green.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Text(tr('💵 پارەی لای من'), style: const TextStyle(fontSize: 15)),
                      Text(
                        _m(d.balance),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: _green),
                      ),
                      if (d.pending > 0) Text(tr('⏳ چاوەڕێی وەرگرتن: {0}', [_m(d.pending)]), style: const TextStyle(color: VC.orange)),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                        onPressed: () => _handover(d),
                        icon: const Icon(Icons.payments, color: Colors.white),
                        label: Text(tr('ڕادەستکردنی پارە'), style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
              if (!widget.admin) ..._staffPart(d, key, now),
              if (widget.admin) ..._adminPart(d),
              const SizedBox(height: 10),
              Text(tr('ڕادەستکردنەکانم'), style: const TextStyle(fontWeight: FontWeight.bold)),
              ...[...d.outMoves]
                  .where((m) => m['status'] != 'replaced')
                  .toList()
                  .reversed
                  .take(12)
                  .map(
                    (m) => ListTile(
                      dense: true,
                      leading: Icon(
                        m['status'] == 'received' ? Icons.check_circle : Icons.hourglass_top,
                        color: m['status'] == 'received' ? _green : VC.orange,
                      ),
                      title: Text('${_m((m['amount'] as num?) ?? 0)} → ${m['toUid'] == AccountsService.managerId ? tr('بەڕێوەبەر') : m['toName']}'),
                      subtitle: Text(AppStore.formatTimestamp(m['receivedAt'] ?? m['createdAt'])),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _staffPart(_MyData d, String key, DateTime now) {
    final today = d.pays.where((p) {
      final t = tsDate(p['createdAt']);
      return t != null && t.year == now.year && t.month == now.month && t.day == now.day;
    }).length;
    final weekStart = DateTime(now.year, now.month, now.day).subtract(Duration(days: (now.weekday + 1) % 7)); // هەفتە لە شەممەوە
    final week = d.pays.where((p) => tsDate(p['createdAt'])?.isAfter(weekStart) ?? false).length;
    final mo = AccountsService.monthOf(d.pays, key);
    final adj = d.adjust.where((a) => a['month'] == key).toList();
    final bonus = adj.where((a) => ((a['amount'] as num?) ?? 0) > 0).fold<num>(0, (s, a) => s + (a['amount'] as num));
    final ded = adj.where((a) => ((a['amount'] as num?) ?? 0) < 0).fold<num>(0, (s, a) => s - (a['amount'] as num));
    final vipW = d.vipWork.where((w) => w['month'] == key).toList();
    final vipShare = vipW.fold<num>(0, (a, w) => a + ((w['nurseShare'] as num?) ?? 0));
    final vipHours = vipW.fold<num>(0, (a, w) => a + ((w['hours'] as num?) ?? 0));
    final earned = (mo.base * d.percent / 100).round() + vipShare;
    return [
      Row(children: [_stat(tr('ئەمڕۆ'), '$today', _teal), _stat(tr('ئەم هەفتەیە'), '$week', _teal), _stat(tr('ئەم مانگە'), '${mo.visits}', _teal)]),
      Text(
        tr('ژمارەی سەردانەکان'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: VC.muted),
      ),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('حەقی ئەم مانگە ({0})', [_monthLabel(key)]), style: const TextStyle(fontWeight: FontWeight.bold)),
              const Divider(),
              _row(tr('کۆی واسڵەکانم'), _m(mo.income)),
              if (mo.income - mo.base - mo.vip > 0) _row(tr('پارەی فەحس (بۆ تاقیگە، حیساب ناکرێت)'), _m(mo.income - mo.base - mo.vip), color: VC.muted),
              if (mo.vip > 0) _row(tr('پارەی VIP کە وەرمگرتووە'), _m(mo.vip), color: VC.muted),
              _row(tr('ڕێژەی من'), '${d.percent}%'),
              if (vipHours > 0) _row(tr('⭐ VIP: {0} کاتژمێری من', [vipHours]), '+${_m(vipShare)}', color: const Color(0xFFB8860B)),
              _row(tr('حەق'), _m(earned)),
              if (bonus > 0) _row(tr('پاداشت'), '+${_m(bonus)}', color: _green),
              if (ded > 0) _row(tr('بڕین'), '−${_m(ded)}', color: VC.red),
              const Divider(),
              _row(tr('کۆی خەمڵێنراو'), _m(earned + bonus - ded), bold: true),
              for (final a in adj)
                Text(
                  '${((a['amount'] as num) >= 0) ? '🎁' : '➖'} ${_m((a['amount'] as num).abs())} — ${a['reason'] ?? ''}',
                  style: const TextStyle(fontSize: 12, color: VC.muted),
                ),
            ],
          ),
        ),
      ),
      if (d.payroll.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(tr('پسوولەکانی مووچە'), style: const TextStyle(fontWeight: FontWeight.bold)),
        for (final p in d.payroll)
          Card(
            child: ExpansionTile(
              leading: Icon(p['paid'] == true ? Icons.check_circle : Icons.receipt_long, color: p['paid'] == true ? _green : VC.orange),
              title: Text('${_monthLabel((p['month'] ?? '').toString())} — ${_m((p['net'] as num?) ?? 0)}'),
              subtitle: Text(p['paid'] == true ? tr('پێدرا ✓') : tr('هێشتا نەدراوە')),
              childrenPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                _row(tr('سەردان'), '${p['visits'] ?? 0}'),
                _row(tr('کۆی واسڵەکان'), _m((p['income'] as num?) ?? 0)),
                _row(tr('ڕێژە'), '${p['percent'] ?? 0}%'),
                _row(tr('حەق'), _m((p['earned'] as num?) ?? 0)),
                _row(tr('پاداشت'), _m((p['bonus'] as num?) ?? 0)),
                _row(tr('بڕین'), _m((p['deduction'] as num?) ?? 0)),
                _row(tr('کۆی دەستکەوت'), _m((p['net'] as num?) ?? 0), bold: true),
              ],
            ),
          ),
      ],
    ];
  }

  List<Widget> _adminPart(_MyData d) {
    return [
      const SizedBox(height: 8),
      Text(tr('داواکاری ڕادەستکردن بۆ من'), style: const TextStyle(fontWeight: FontWeight.bold)),
      CashRequestsList(toUid: widget.account.uid, byName: widget.account.name, onChanged: _reload),
      const SizedBox(height: 8),
      Text(tr('ئەو پارانەی وەرمگرتوون'), style: const TextStyle(fontWeight: FontWeight.bold)),
      for (final m in d.inMoves.where((m) => m['status'] == 'received').toList().reversed.take(20))
        ListTile(
          dense: true,
          leading: const Icon(Icons.call_received, color: _green),
          title: Text('${m['fromName'] ?? ''}: ${_m((m['amount'] as num?) ?? 0)}'),
          subtitle: Text(AppStore.formatTimestamp(m['receivedAt'])),
        ),
    ];
  }
}

class _MyData {
  List<Map<String, dynamic>> pays = [];
  List<Map<String, dynamic>> outMoves = [];
  List<Map<String, dynamic>> inMoves = [];
  List<Map<String, dynamic>> adjust = [];
  List<Map<String, dynamic>> payroll = [];
  List<Map<String, dynamic>> vipWork = [];
  num balance = 0;
  num pending = 0;
  num percent = 0;
  num get baseRatio {
    final net = pays.fold<num>(0, (s, p) => s + paymentNet(p));
    return net <= 0 ? 1 : pays.fold<num>(0, (s, p) => s + paymentBase(p)) / net;
  }
}

// ================================================================ داواکارییەکانی ڕادەستکردن (بۆ بەڕێوەبەر یان ئادمین)
class CashRequestsList extends StatefulWidget {
  final String toUid;
  final String byName;
  final VoidCallback? onChanged;
  const CashRequestsList({super.key, required this.toUid, required this.byName, this.onChanged});

  @override
  State<CashRequestsList> createState() => _CashRequestsListState();
}

class _CashRequestsListState extends State<CashRequestsList> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _s = AccountsService.streamRequestsTo(widget.toUid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _s,
      builder: (context, snap) {
        if (snap.hasError) return Text(tr('هەڵە: {0}', [snap.error]));
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Text(tr('هیچ داواکارییەک نییە'), style: const TextStyle(color: VC.muted)),
          );
        }
        return Column(
          children: [
            for (final d in docs)
              Card(
                color: VC.orangeSoft,
                child: ListTile(
                  leading: vIcon(Icons.payments, VC.orange),
                  title: Text('${d.data()['fromName'] ?? ''}: ${_m((d.data()['amount'] as num?) ?? 0)}'),
                  subtitle: Text(AppStore.formatTimestamp(d.data()['createdAt'])),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _green),
                    onPressed: () async {
                      final m = {...d.data(), 'id': d.id};
                      if (!await _confirm(context, tr('وەرگرتنی پارە'), tr('{0} لە {1} وەرت گرت؟', [_m((m['amount'] as num?) ?? 0), m['fromName'] ?? ''])))
                        return;
                      try {
                        await AccountsService.receive(m, widget.byName);
                        if (context.mounted) _snack(context, tr('وەرگیرا ✓'));
                        if (widget.toUid == AccountsService.managerId && m['fromKind'] == 'staff' && context.mounted) {
                          final share = await AccountsService.shareOfHandover((m['fromUid'] ?? '').toString(), (m['amount'] as num?) ?? 0);
                          if (share > 0 && context.mounted)
                            await payShareDialog(context, (m['fromUid'] ?? '').toString(), (m['fromName'] ?? '').toString(), share);
                        }
                        widget.onChanged?.call();
                      } catch (e) {
                        if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
                      }
                    },
                    child: Text(tr('وەرگرتنی پارە'), style: const TextStyle(color: Colors.white)),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ================================================================ بەڕێوەبەر: بەشی حسابات
class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: VAppBar(
          title: Text(tr('حسابات')),
          actions: [
            IconButton(
              tooltip: tr('حسابی تاقیگە'),
              icon: const Icon(Icons.biotech),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LabAccountScreen(manager: true))),
            ),
            IconButton(
              tooltip: tr('ڕێژەی حەقی ستاف'),
              icon: const Icon(Icons.percent),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _PercentsScreen())),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: const Icon(Icons.groups), text: tr('پارە لای کێیە')),
              Tab(icon: const Icon(Icons.payments), text: tr('ڕادەستکردن')),
              Tab(icon: const Icon(Icons.shopping_cart), text: tr('خەرجییەکان')),
              Tab(icon: const Icon(Icons.bar_chart), text: tr('ڕاپۆرت')),
            ],
          ),
        ),
        body: const TabBarView(children: [_HoldersTab(), _HandoverTab(), _ExpensesTab(), _ReportsTab()]),
      ),
    );
  }
}

// ---------------------------------------------------------------- پارە لای کێیە
class _HoldersTab extends StatefulWidget {
  const _HoldersTab();
  @override
  State<_HoldersTab> createState() => _HoldersTabState();
}

class _HoldersTabState extends State<_HoldersTab> {
  late Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final pays = await AccountsService.allPayments();
    final moves = await AccountsService.allMoves();
    final staff = await AccountsService.payStaff();
    final admins = await AccountsService.admins();
    final key = monthKey(DateTime.now());
    final roles = await AccountsService.rolePercents();
    final own = {for (final d in (await AccountsService.staffPay.get()).docs) d.id: d.data()['percent'] as num?};
    final out = <Map<String, dynamic>>[];
    for (final u in staff) {
      final p = pays.where((x) => x['staffUid'] == u.uid).toList();
      final o = moves.where((m) => m['fromUid'] == u.uid).toList();
      out.add({
        'user': u,
        'kind': 'staff',
        'balance': AccountsService.staffBalance(p, o),
        'month': AccountsService.monthOf(p, key),
        'percent':
            (own[u.uid] ?? roles[u.staffRole] ?? 0) *
            (p.fold<num>(0, (s, x) => s + paymentNet(x)) <= 0 ? 1 : p.fold<num>(0, (s, x) => s + paymentBase(x)) / p.fold<num>(0, (s, x) => s + paymentNet(x))),
      });
    }
    for (final u in admins) {
      final i = moves.where((m) => m['toUid'] == u.uid).toList();
      final o = moves.where((m) => m['fromUid'] == u.uid).toList();
      final b = AccountsService.adminBalance(i, o);
      if (b != 0 || i.isNotEmpty) out.add({'user': u, 'kind': 'admin', 'balance': b});
    }
    final mgr = AccountsService.sumMoves(moves.where((m) => m['toUid'] == AccountsService.managerId));
    out.insert(0, {'manager': mgr});
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => setState(() => _f = _load()),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError)
            return ListView(
              children: [
                Padding(padding: const EdgeInsets.all(16), child: Text(tr('هەڵە: {0}', [snap.error]))),
              ],
            );
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final l = snap.data!;
          final people = l.skip(1).toList()..sort((a, b) => (b['balance'] as num).compareTo(a['balance'] as num));
          final outside = people.fold<num>(0, (s, p) => s + (p['balance'] as num));
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Row(
                children: [
                  _stat(tr('لای بەڕێوەبەر (کۆی وەرگیراو)'), _m(l.first['manager'] as num), _green),
                  _stat(tr('هێشتا لای ستاف و ئادمین'), _m(outside), VC.orange),
                ],
              ),
              const SizedBox(height: 6),
              for (final p in people)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: p['kind'] == 'admin' ? VC.blueSoft : _teal.withValues(alpha: 0.1),
                      child: Icon(p['kind'] == 'admin' ? Icons.shield : Icons.person, color: p['kind'] == 'admin' ? VC.blue : _teal),
                    ),
                    title: Text((p['user'] as UserAccount).name),
                    subtitle: Text(
                      p['kind'] == 'admin'
                          ? tr('ئادمین')
                          : '${tr('{0} · ئەم مانگە: {1} سەردان', [Catalog.nameOf(Catalog.staffRoles, (p['user'] as UserAccount).staffRole, 'ku'), (p['month'] as StaffMonth).visits])}'
                                '${(p['balance'] as num) > 0 ? '\n${tr('٪{0} بۆ ستاف: {1} · ٪{2} بۆ ئەپەکە: {3}', [p['percent'], _m(((p['balance'] as num) * (p['percent'] as num) / 100).round()), 100 - (p['percent'] as num), _m((p['balance'] as num) - ((p['balance'] as num) * (p['percent'] as num) / 100).round())])}' : ''}',
                    ),
                    trailing: Text(
                      _m(p['balance'] as num),
                      style: TextStyle(fontWeight: FontWeight.bold, color: (p['balance'] as num) > 0 ? VC.orangeDark : _green),
                    ),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StaffAccountScreen(user: p['user'] as UserAccount, admin: p['kind'] == 'admin'),
                        ),
                      );
                      if (mounted) setState(() => _f = _load());
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- داواکارییەکانی ڕادەستکردن + مێژوو
class _HandoverTab extends StatefulWidget {
  const _HandoverTab();
  @override
  State<_HandoverTab> createState() => _HandoverTabState();
}

class _HandoverTabState extends State<_HandoverTab> {
  late Future<List<Map<String, dynamic>>> _f = AccountsService.allMoves();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text(tr('داواکاری ڕادەستکردن بۆ بەڕێوەبەر'), style: const TextStyle(fontWeight: FontWeight.bold)),
        CashRequestsList(toUid: AccountsService.managerId, byName: 'بەڕێوەبەر', onChanged: () => setState(() => _f = AccountsService.allMoves())),
        const Divider(),
        Text(tr('هەموو ڕادەستکردنەکان (کێ، بۆ کێ، کەی)'), style: const TextStyle(fontWeight: FontWeight.bold)),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData)
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(color: _teal)),
              );
            final l = snap.data!.where((m) => m['status'] == 'received').toList()
              ..sort((a, b) => (tsDate(b['receivedAt'])?.millisecondsSinceEpoch ?? 0).compareTo(tsDate(a['receivedAt'])?.millisecondsSinceEpoch ?? 0));
            if (l.isEmpty)
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Text(tr('هیچ شتێک نییە'), style: const TextStyle(color: VC.muted)),
              );
            return Column(
              children: [
                for (final m in l.take(60))
                  ListTile(
                    dense: true,
                    leading: Icon(
                      m['toUid'] == AccountsService.managerId ? Icons.account_balance : Icons.shield,
                      color: m['toUid'] == AccountsService.managerId ? _green : VC.blue,
                    ),
                    title: Text('${m['fromName'] ?? ''} → ${m['toUid'] == AccountsService.managerId ? tr('بەڕێوەبەر') : tr('ئادمین: {0}', [m['toName']])}'),
                    subtitle: Text(tr('وەرگیرا لەلایەن {0} · {1}', [m['receivedByName'] ?? '', AppStore.formatTimestamp(m['receivedAt'])])),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_m((m['amount'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
                        ManagerDeleteButton(
                          ref: AccountsService.moves.doc(m['id'].toString()),
                          what: 'ڕادەستکردنی پارە',
                          label: '${m['fromName'] ?? ''}: ${_m((m['amount'] as num?) ?? 0)}',
                          onDone: () => setState(() => _f = AccountsService.allMoves()),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- خەرجییەکان
class _ExpensesTab extends StatefulWidget {
  const _ExpensesTab();
  @override
  State<_ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<_ExpensesTab> {
  String _month = monthKey(DateTime.now());
  late Stream<QuerySnapshot<Map<String, dynamic>>> _s = _stream();
  Stream<QuerySnapshot<Map<String, dynamic>>> _stream() => AccountsService.expenses.where('month', isEqualTo: _month).snapshots();

  void _setMonth(String k) => setState(() {
    _month = k;
    _s = _stream();
  });

  Future<void> _add() async {
    final amount = TextEditingController();
    final note = TextEditingController();
    String cat = AccountsService.expenseCategories.first;
    DateTime date = DateTime.now();
    Uint8List? photo;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('زیادکردنی خەرجی')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr('بڕ (دینار)'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: cat,
                    decoration: InputDecoration(labelText: tr('جۆر'), border: const OutlineInputBorder()),
                    items: [for (final c in AccountsService.expenseCategories) DropdownMenuItem(value: c, child: Text(tr(c)))],
                    onChanged: (v) => setD(() => cat = v ?? cat),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: note,
                    decoration: InputDecoration(labelText: tr('تێبینی'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text(tr('بەروار: {0}', ['${date.year}/${date.month}/${date.day}']))),
                      TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2025), lastDate: DateTime.now());
                          if (d != null) setD(() => date = d);
                        },
                        child: Text(tr('گۆڕین')),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      if (photo != null) Image.memory(photo!, width: 50, height: 50, fit: BoxFit.cover),
                      TextButton.icon(
                        onPressed: () async {
                          final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 45, maxWidth: 900, maxHeight: 900);
                          if (img == null) return;
                          final b = await img.readAsBytes();
                          if (b.length <= 200 * 1024) setD(() => photo = b);
                        },
                        icon: const Icon(Icons.photo),
                        label: Text(tr('وێنەی وەسڵ (ئارەزوومەندانە)')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوت'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final v = num.tryParse(AppStore.normalizeDigits(amount.text.trim()));
    if (v == null || v <= 0) {
      if (mounted) _snack(context, tr('تکایە بڕێکی دروست بنووسە'), VC.orange);
      return;
    }
    try {
      await AccountsService.addExpense(amount: v, category: cat, note: note.text, date: date, photo: photo);
      if (mounted) _snack(context, tr('پاشەکەوت کرا ✓'));
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _teal,
        onPressed: _add,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(tr('خەرجی'), style: const TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          _MonthBar(month: _month, onChanged: _setMonth),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _s,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
                final docs = [...snap.data!.docs]
                  ..sort((a, b) => (tsDate(b.data()['date'])?.millisecondsSinceEpoch ?? 0).compareTo(tsDate(a.data()['date'])?.millisecondsSinceEpoch ?? 0));
                final total = docs.fold<num>(0, (s, d) => s + ((d.data()['amount'] as num?) ?? 0));
                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  children: [
                    Row(children: [_stat(tr('کۆی خەرجی ئەم مانگە'), _m(total), VC.red)]),
                    if (docs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(tr('هیچ خەرجییەک نییە'), style: const TextStyle(color: VC.muted)),
                        ),
                      ),
                    for (final d in docs)
                      Card(
                        child: ListTile(
                          leading: d.data()['photo'] is Blob
                              ? GestureDetector(
                                  onTap: () => showDialog(
                                    context: context,
                                    builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory((d.data()['photo'] as Blob).bytes))),
                                  ),
                                  child: Image.memory((d.data()['photo'] as Blob).bytes, width: 44, height: 44, fit: BoxFit.cover),
                                )
                              : const Icon(Icons.shopping_cart, color: VC.red),
                          title: Text('${tr((d.data()['category'] ?? '').toString())} — ${_m((d.data()['amount'] as num?) ?? 0)}'),
                          subtitle: Text(
                            '${AppStore.formatTimestamp(d.data()['date'])}${(d.data()['note'] ?? '').toString().isNotEmpty ? '\n${d.data()['note']}' : ''}',
                          ),
                          // دەستلێدان: دەستکاری خەرجی
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ManagerEditScreen(ref: AccountsService.expenses.doc(d.id), what: 'خەرجی'),
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: VC.red),
                            onPressed: () async {
                              if (!await _confirm(context, tr('سڕینەوەی خەرجی'), tr('ئەم خەرجییە بسڕدرێتەوە؟'))) return;
                              try {
                                await AccountsService.deleteExpense(d.id, d.data());
                              } catch (e) {
                                if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const _MonthBar({required this.month, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isCurrent = month == monthKey(DateTime.now());
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => onChanged(prevMonthKey(month))),
        Text(_monthLabel(month), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        IconButton(icon: const Icon(Icons.chevron_left), onPressed: isCurrent ? null : () => onChanged(nextMonthKey(month))),
      ],
    );
  }
}

// ---------------------------------------------------------------- ڕاپۆرتی مانگانە و ساڵانە
class _ReportsTab extends StatefulWidget {
  const _ReportsTab();
  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  bool _yearMode = false;
  String _month = monthKey(DateTime.now());
  int _year = DateTime.now().year;
  late Future<Map<String, dynamic>> _f = _load();

  Future<Map<String, dynamic>> _load() async {
    if (_yearMode) {
      final saved = (await AccountsService.yearly.doc('$_year').get()).data();
      if (saved != null && _year < DateTime.now().year) return saved;
      return AccountsService.computeYear(_year);
    }
    final saved = (await AccountsService.monthly.doc(_month).get()).data();
    if (saved != null && saved['closed'] == true) return saved;
    return AccountsService.computeMonth(_month);
  }

  void _reload() => setState(() => _f = _load());

  Future<void> _closeMonth(Map<String, dynamic> r) async {
    if (!await _confirm(
      context,
      tr('داخستنی مانگ'),
      tr('مانگی {0} دادەخرێت و پسوولەی مووچەی هەموو ستاف دروست دەبێت. دوای داخستن، داشکاندن و پاداشت و خەرجی ئەو مانگە ناگۆڕدرێن.', [_monthLabel(_month)]),
    )) {
      return;
    }
    try {
      await AccountsService.computeMonth(_month, close: true);
      if (mounted) _snack(context, tr('مانگەکە داخرا ✓'));
      _reload();
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(tr('مانگانە'))),
              ButtonSegment(value: true, label: Text(tr('ساڵانە'))),
            ],
            selected: {_yearMode},
            onSelectionChanged: (s) => setState(() {
              _yearMode = s.first;
              _f = _load();
            }),
          ),
        ),
        if (_yearMode)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() {
                  _year--;
                  _f = _load();
                }),
              ),
              Text('$_year', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: _year >= DateTime.now().year
                    ? null
                    : () => setState(() {
                        _year++;
                        _f = _load();
                      }),
              ),
            ],
          )
        else
          _MonthBar(
            month: _month,
            onChanged: (k) => setState(() {
              _month = k;
              _f = _load();
            }),
          ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _f,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
              final r = snap.data!;
              num n(String k) => (r[k] as num?) ?? 0;
              final closed = r['closed'] == true;
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Row(children: [_stat(tr('داهات'), _m(n('income')), _teal), _stat(tr('حەقی ستاف'), _m(n('staffPay')), VC.blue)]),
                  Row(
                    children: [_stat(tr('خەرجی'), _m(n('expenses')), VC.red), _stat(tr('قازانج'), _m(n('profit')), n('profit') >= 0 ? _green : VC.red)],
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          _row(tr('ژمارەی سەردان (واسڵ)'), '${n('visits').toInt()}'),
                          _row(tr('داشکاندن'), _m(n('discounts'))),
                          if (!_yearMode) _row(tr('دۆخ'), closed ? tr('🔒 داخراوە') : tr('کراوە'), color: closed ? _green : VC.orange),
                        ],
                      ),
                    ),
                  ),
                  if (_yearMode && r['months'] is Map) ...[
                    Text(tr('بەپێی مانگ'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    for (final e in (Map<String, dynamic>.from(r['months'] as Map).entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
                      _row(_monthLabel(e.key), tr('داهات {0} · قازانج {1}', [_m((e.value['income'] as num?) ?? 0), _m((e.value['profit'] as num?) ?? 0)])),
                  ],
                  if (!_yearMode && r['byStaff'] is Map) ...[
                    const SizedBox(height: 6),
                    Text(tr('بەپێی ستاف'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    for (final s in Map<String, dynamic>.from(r['byStaff'] as Map).values.where((s) => (s['visits'] ?? 0) > 0 || (s['net'] ?? 0) != 0))
                      Card(
                        child: ListTile(
                          dense: true,
                          title: Text('${s['name'] ?? ''}'),
                          subtitle: Text(tr('{0} سەردان · داهات {1} · {2}%', [s['visits'] ?? 0, _m((s['income'] as num?) ?? 0), s['percent'] ?? 0])),
                          trailing: Text(_m((s['net'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                  ],
                  if (!_yearMode && r['byService'] is Map && (r['byService'] as Map).isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(tr('بەپێی پرۆسیجەر و فەحس'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    for (final e in (Map<String, dynamic>.from(
                      r['byService'] as Map,
                    ).entries.toList()..sort((a, b) => (b.value as num).compareTo(a.value as num))))
                      _row(e.key, _m(e.value as num)),
                  ],
                  if (!_yearMode && r['byCategory'] is Map && (r['byCategory'] as Map).isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(tr('خەرجی بەپێی جۆر'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    for (final e in Map<String, dynamic>.from(r['byCategory'] as Map).entries) _row(tr(e.key), _m(e.value as num)),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(onPressed: _reload, icon: const Icon(Icons.refresh), label: Text(tr('نوێکردنەوە'))),
                      OutlinedButton.icon(onPressed: () => _exportCsv(r), icon: const Icon(Icons.download), label: Text(tr('دابەزاندن (Excel)'))),
                      if (!_yearMode && !closed && monthStart(_month).isBefore(monthStart(monthKey(DateTime.now()))))
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: _teal),
                          onPressed: () => _closeMonth(r),
                          icon: const Icon(Icons.lock, color: Colors.white),
                          label: Text(tr('داخستنی مانگ و دروستکردنی مووچە'), style: const TextStyle(color: Colors.white)),
                        ),
                    ],
                  ),
                  if (!_yearMode && closed) _PayrollList(month: _month),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _exportCsv(Map<String, dynamic> r) async {
    num n(String k) => (r[k] as num?) ?? 0;
    final rows = <List<Object?>>[
      [_yearMode ? 'ساڵ' : 'مانگ', _yearMode ? _year : _month],
      ['سەردان', n('visits')],
      ['داهات', n('income')],
      ['داشکاندن', n('discounts')],
      ['حەقی ستاف', n('staffPay')],
      ['خەرجی', n('expenses')],
      ['قازانج', n('profit')],
      [],
    ];
    if (r['byStaff'] is Map) {
      rows.add(['ستاف', 'سەردان', 'داهات', 'ڕێژە', 'حەق', 'پاداشت', 'بڕین', 'کۆ']);
      for (final s in Map<String, dynamic>.from(r['byStaff'] as Map).values) {
        rows.add([s['name'], s['visits'], s['income'], s['percent'], s['earned'], s['bonus'], s['deduction'], s['net']]);
      }
    }
    if (r['months'] is Map) {
      rows.add(['مانگ', 'داهات', 'قازانج']);
      for (final e in Map<String, dynamic>.from(r['months'] as Map).entries) {
        rows.add([e.key, e.value['income'], e.value['profit']]);
      }
    }
    await _downloadCsv('vitarin_${_yearMode ? _year : _month}.csv', rows);
  }
}

class _PayrollList extends StatefulWidget {
  final String month;
  const _PayrollList({required this.month});
  @override
  State<_PayrollList> createState() => _PayrollListState();
}

class _PayrollListState extends State<_PayrollList> {
  late Future<List<Map<String, dynamic>>> _f = AccountsService.payrollMonth(widget.month);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _f,
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Text(tr('مووچەی ستاف'), style: const TextStyle(fontWeight: FontWeight.bold)),
            for (final p in snap.data!)
              Card(
                child: ListTile(
                  title: Text('${p['name'] ?? ''} — ${_m((p['net'] as num?) ?? 0)}'),
                  subtitle: Text(p['paid'] == true ? tr('پێدرا ✓ {0}', [AppStore.formatTimestamp(p['paidAt'])]) : tr('هێشتا نەدراوە')),
                  leading: ManagerDeleteButton(
                    ref: AccountsService.payroll.doc(p['id'].toString()),
                    what: 'پسوولەی مووچە',
                    label: '${p['name'] ?? ''} (${p['month'] ?? ''})',
                    onDone: () => setState(() => _f = AccountsService.payrollMonth(widget.month)),
                  ),
                  trailing: p['paid'] == true
                      ? const Icon(Icons.check_circle, color: _green)
                      : ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: _green),
                          onPressed: () async {
                            try {
                              await AccountsService.markPaid(p);
                              setState(() => _f = AccountsService.payrollMonth(widget.month));
                            } catch (e) {
                              if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
                            }
                          },
                          child: Text(tr('پێدرا'), style: const TextStyle(color: Colors.white)),
                        ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- ڕێژەی حەق بەپێی ڕۆڵ
class _PercentsScreen extends StatefulWidget {
  const _PercentsScreen();
  @override
  State<_PercentsScreen> createState() => _PercentsScreenState();
}

class _PercentsScreenState extends State<_PercentsScreen> {
  late Future<Map<String, num>> _f = AccountsService.rolePercents();

  @override
  Widget build(BuildContext context) {
    final roles = {Catalog.roleNurse: tr('پەرستار'), 'role_resident': tr('دکتۆری نیشتەجێی خولاوە'), Catalog.roleLab: tr('تاقیگە')};
    return Scaffold(
      appBar: VAppBar(title: Text(tr('ڕێژەی حەقی ستاف')), ),
      body: FutureBuilder<Map<String, num>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final p = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(
                tr(
                  'ڕێژەی سەدی لە کۆی واسڵی هەر سەردانێک (دوای داشکاندن). دەتوانیت بۆ هەر ستافێک بە جیا لە حسابەکەیدا بیگۆڕیت. ئادمین و دکتۆری پسپۆڕ ناژمێردرێن.',
                ),
                style: const TextStyle(color: VC.muted),
              ),
              const SizedBox(height: 8),
              FutureBuilder<Map<String, dynamic>>(
                future: AccountsService.travelConfig(),
                builder: (context, tc) {
                  final cfg = tc.data;
                  if (cfg == null) return const SizedBox.shrink();
                  final tiers = (cfg['tiers'] as List).cast<Map<String, dynamic>>();
                  num prev = 0;
                  final lines = <String>[];
                  for (final t in tiers) {
                    lines.add(tr('{0} تا {1} کم: {2}', [prev, t['km'], _m((t['price'] as num?) ?? 0)]));
                    prev = (t['km'] as num?) ?? 0;
                  }
                  return Card(
                    child: ListTile(
                      leading: vIcon(Icons.directions_car, VC.blue),
                      title: Text(tr('کرێی ڕێگا (بەپێی کیلۆمەتر)')),
                      subtitle: Text(
                        [
                          ...lines,
                          tr('شەو (١١ی شەو تا ٧ی بەیانی): +{0}', [_m(cfg['night'] as num)]),
                          tr('فریاکەوتن: +{0}', [_m(cfg['emergency'] as num)]),
                        ].join('\n'),
                      ),
                      trailing: const Icon(Icons.edit, color: _teal),
                      onTap: () async {
                        final ctl = [for (final t in tiers) (TextEditingController(text: '${t['km']}'), TextEditingController(text: '${t['price']}'))];
                        final night = TextEditingController(text: '${cfg['night']}');
                        final em = TextEditingController(text: '${cfg['emergency']}');
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (dc) => AlertDialog(
                            title: Text(tr('کرێی ڕێگا')),
                            content: SizedBox(
                              width: double.maxFinite,
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(tr('بۆ هەر پلەیەک: تا چەند کیلۆمەتر و نرخەکەی.'), style: const TextStyle(color: VC.muted)),
                                    const SizedBox(height: 10),
                                    for (final c in ctl)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: c.$1,
                                                keyboardType: TextInputType.number,
                                                decoration: InputDecoration(labelText: tr('تا (کم)'), border: const OutlineInputBorder(), isDense: true),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: TextField(
                                                controller: c.$2,
                                                keyboardType: TextInputType.number,
                                                decoration: InputDecoration(labelText: tr('بڕ (دینار)'), border: const OutlineInputBorder(), isDense: true),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    TextField(
                                      controller: night,
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(labelText: tr('زیادەی شەو'), border: const OutlineInputBorder(), isDense: true),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: em,
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(labelText: tr('زیادەی فریاکەوتن'), border: const OutlineInputBorder(), isDense: true),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
                              ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوت'))),
                            ],
                          ),
                        );
                        if (ok != true) return;
                        num n(TextEditingController c) => num.tryParse(AppStore.normalizeDigits(c.text.trim())) ?? 0;
                        final newTiers = [
                          for (final c in ctl)
                            if (n(c.$1) > 0) {'km': n(c.$1), 'price': n(c.$2)},
                        ];
                        await AccountsService.setTravelConfig(newTiers, n(night), n(em));
                        setState(() {});
                      },
                    ),
                  );
                },
              ),
              FutureBuilder<num>(
                future: AccountsService.sampleFee(),
                builder: (context, fee) => Card(
                  child: ListTile(
                    leading: vIcon(Icons.bloodtype, VC.red),
                    title: Text(tr('نرخی سەحب (وەرگرتنی نموونە)')),
                    subtitle: Text(tr('لە هەر فایلێکی فەحسدا خۆکار دەچێتە واسڵ؛ پارەی فەحس بۆ پەرستار حیساب ناکرێت.')),
                    trailing: Text(
                      _m(fee.data ?? 0),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: _teal),
                    ),
                    onTap: () async {
                      final v = await _askNumber(context, tr('نرخی سەحب'), label: tr('بڕ (دینار)'), initial: '${fee.data ?? 0}');
                      if (v == null || v < 0) return;
                      await AccountsService.setSampleFee(v);
                      setState(() {});
                    },
                  ),
                ),
              ),
              for (final e in roles.entries)
                Card(
                  child: ListTile(
                    title: Text(e.value),
                    trailing: Text(
                      p[e.key] == null ? tr('دیاری نەکراوە') : '${p[e.key]}%',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _teal),
                    ),
                    onTap: () async {
                      final v = await _askNumber(context, e.value, label: tr('ڕێژە (%)'), initial: '${p[e.key] ?? 0}');
                      if (v == null || v < 0 || v > 100) return;
                      await AccountsService.setRolePercent(e.key, v);
                      setState(() => _f = AccountsService.rolePercents());
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// بەڕێوەبەر: دابەشبوونی پارەی لای ستاف — ٪ بۆ ستاف و ٪ بۆ ئەپەکە
class _SplitCard extends StatelessWidget {
  final num balance;
  final num percent;
  final String role;
  final num baseRatio; // بەشی بێ فەحس لە پارەکە
  const _SplitCard({required this.balance, required this.percent, required this.role, this.baseRatio = 1});

  @override
  Widget build(BuildContext context) {
    final staff = (balance * baseRatio * percent / 100).round();
    final app = balance - staff;
    final who = role == Catalog.roleNurse
        ? tr('پەرستار')
        : role == 'role_resident'
        ? tr('دکتۆر')
        : Catalog.nameOf(Catalog.staffRoles, role, 'ku');
    Widget side(String title, num v, Color c) => Expanded(
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: c),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(_m(v), style: TextStyle(fontSize: 15, color: c)),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Row(
          children: [
            side(tr('٪{0} بۆ {1}', [percent, who]), staff, _teal),
            Container(width: 1, height: 44, color: VC.lineDark),
            side(tr('٪{0} بۆ ئەپەکە', [100 - percent]), app, _green),
          ],
        ),
      ),
    );
  }
}

// ================================================================ بەڕێوەبەر: حسابی کەسێک
class StaffAccountScreen extends StatefulWidget {
  final UserAccount user;
  final bool admin;
  const StaffAccountScreen({super.key, required this.user, this.admin = false});

  @override
  State<StaffAccountScreen> createState() => _StaffAccountScreenState();
}

class _StaffAccountScreenState extends State<StaffAccountScreen> {
  String _month = monthKey(DateTime.now());
  late Future<_MyData> _f = _load();

  Future<_MyData> _load() async {
    final uid = widget.user.uid;
    final d = _MyData();
    d.outMoves = await AccountsService.movesFrom(uid);
    if (widget.admin) {
      d.inMoves = await AccountsService.movesTo(uid);
      d.balance = AccountsService.adminBalance(d.inMoves, d.outMoves);
    } else {
      d.pays = await AccountsService.paymentsOfStaff(uid);
      d.balance = AccountsService.staffBalance(d.pays, d.outMoves);
      d.percent = await AccountsService.percentOf(uid, widget.user.staffRole);
      d.adjust = await AccountsService.adjustmentsOf(uid);
      d.payroll = await AccountsService.payrollOf(uid);
    }
    d.pending = AccountsService.sumMoves(d.outMoves, status: 'requested');
    return d;
  }

  void _reload() => setState(() => _f = _load());

  Future<void> _run(Future<void> Function() f, String ok) async {
    try {
      await f();
      if (mounted) _snack(context, ok);
      _reload();
    } catch (e) {
      if (mounted) _snack(context, tr('هەڵە: {0}', [e]), VC.red);
    }
  }

  Future<void> _discount(Map<String, dynamic> p) async {
    final amount = TextEditingController(text: ((p['discount'] as num?) ?? 0) > 0 ? '${p['discount']}' : '');
    final reason = TextEditingController(text: (p['discountReason'] ?? '').toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('داشکاندن')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('{0} · واسڵ {1} · کۆ: {2}', [p['patientName'] ?? '', p['receiptNo'] ?? '', _m((p['total'] as num?) ?? 0)])),
            const SizedBox(height: 8),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('بڕی داشکاندن (دینار)'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reason,
              decoration: InputDecoration(labelText: tr('هۆکار (بۆ نموونە: خێزانی ستاف)'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 6),
            Text(tr('تێبینی: خۆت بە جیا ستافەکە ئاگادار بکەرەوە چەند لە نەخۆش وەربگرێت.'), style: const TextStyle(fontSize: 12, color: VC.muted)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('پاشەکەوت'))),
        ],
      ),
    );
    if (ok != true) return;
    final v = num.tryParse(AppStore.normalizeDigits(amount.text.trim())) ?? 0;
    await _run(() => AccountsService.setDiscount(p, v, reason.text), tr('داشکاندن تۆمار کرا ✓'));
  }

  Future<void> _adjust(bool bonus) async {
    final amount = TextEditingController();
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(bonus ? tr('🎁 پاداشت') : tr('➖ بڕین')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('مانگی {0}', [_monthLabel(_month)])),
            const SizedBox(height: 8),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('بڕ (دینار)'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reason,
              decoration: InputDecoration(labelText: tr('هۆکار'), border: const OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(onPressed: () => Navigator.pop(dc, reason.text.trim().isNotEmpty), child: Text(tr('پاشەکەوت'))),
        ],
      ),
    );
    if (ok != true) return;
    final v = num.tryParse(AppStore.normalizeDigits(amount.text.trim()));
    if (v == null || v <= 0) return;
    await _run(() => AccountsService.addAdjustment(widget.user.uid, widget.user.name, _month, bonus ? v : -v, reason.text), tr('تۆمار کرا ✓'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: VAppBar(title: Text(widget.user.name), ),
      body: FutureBuilder<_MyData>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final d = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Card(
                color: _green.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Text(widget.admin ? tr('💵 پارەی لای ئەم ئادمینە') : tr('💵 پارەی لای ئەم ستافە')),
                      Text(
                        _m(d.balance),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: _green),
                      ),
                      if (d.pending > 0) Text(tr('⏳ داواکاری ڕادەستکردن: {0}', [_m(d.pending)]), style: const TextStyle(color: VC.orange)),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                        onPressed: d.balance <= 0
                            ? null
                            : () async {
                                if (!await _confirm(
                                  context,
                                  tr('وەرگرتنی پارە'),
                                  tr('هەموو پارەکەی ({0}) لە {1} وەرت گرت؟ حسابەکەی سفر دەبێتەوە.', [_m(d.balance), widget.user.name]),
                                ))
                                  return;
                                final share = widget.admin ? 0 : (d.balance * d.baseRatio * d.percent / 100).round();
                                await _run(
                                  () => AccountsService.receiveAll(
                                    fromUid: widget.user.uid,
                                    fromName: widget.user.name,
                                    fromKind: widget.admin ? 'admin' : 'staff',
                                    amount: d.balance,
                                  ),
                                  tr('وەرگیرا ✓ حسابەکەی سفر بووەوە.'),
                                );
                                if (mounted && share > 0) await payShareDialog(context, widget.user.uid, widget.user.name, share);
                              },
                        icon: const Icon(Icons.call_received, color: Colors.white),
                        label: Text(tr('وەرگرتنی پارە'), style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
              if (!widget.admin) _SplitCard(balance: d.balance, percent: d.percent, role: widget.user.staffRole, baseRatio: d.baseRatio),
              if (!widget.admin) ..._staffSections(d),
              if (widget.admin) ...[
                Text(tr('پارەی وەرگیراو لە ستاف'), style: const TextStyle(fontWeight: FontWeight.bold)),
                for (final m in d.inMoves.where((m) => m['status'] == 'received'))
                  ListTile(
                    dense: true,
                    title: Text('${m['fromName'] ?? ''}: ${_m((m['amount'] as num?) ?? 0)}'),
                    subtitle: Text(AppStore.formatTimestamp(m['receivedAt'])),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  List<Widget> _staffSections(_MyData d) {
    final mo = AccountsService.monthOf(d.pays, _month);
    final adj = d.adjust.where((a) => a['month'] == _month).toList();
    final pays = d.pays.where((p) => AccountsService.inMonth(p, _month)).toList()
      ..sort((a, b) => (tsDate(b['createdAt'])?.millisecondsSinceEpoch ?? 0).compareTo(tsDate(a['createdAt'])?.millisecondsSinceEpoch ?? 0));
    final bonus = adj.where((a) => ((a['amount'] as num?) ?? 0) > 0).fold<num>(0, (s, a) => s + (a['amount'] as num));
    final ded = adj.where((a) => ((a['amount'] as num?) ?? 0) < 0).fold<num>(0, (s, a) => s - (a['amount'] as num));
    final earned = (mo.base * d.percent / 100).round();
    return [
      Card(
        child: ListTile(
          leading: vIcon(Icons.percent, VC.green),
          title: Text(tr('ڕێژەی حەق: {0}%', [d.percent])),
          subtitle: Text(tr('دەستلێدان بۆ گۆڕین (تایبەت بەم ستافە)')),
          onTap: () async {
            final v = await _askNumber(context, tr('ڕێژەی حەقی {0}', [widget.user.name]), label: tr('ڕێژە (%) — بەتاڵ = هی ڕۆڵەکەی'), initial: '${d.percent}');
            if (v != null && (v < 0 || v > 100)) return;
            await _run(() => AccountsService.setStaffPercent(widget.user.uid, widget.user.name, v), tr('پاشەکەوت کرا ✓'));
          },
        ),
      ),
      _MonthBar(month: _month, onChanged: (k) => setState(() => _month = k)),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _row(tr('سەردان'), '${mo.visits}'),
              _row(tr('کۆی واسڵەکان'), _m(mo.income)),
              if (mo.income - mo.base > 0) _row(tr('پارەی فەحس (بۆ تاقیگە، حیساب ناکرێت)'), _m(mo.income - mo.base), color: VC.muted),
              if (mo.discounts > 0) _row(tr('داشکاندن'), _m(mo.discounts), color: VC.red),
              _row(tr('حەق ({0}%)', [d.percent]), _m(earned)),
              _row(tr('پاداشت'), '+${_m(bonus)}', color: _green),
              _row(tr('بڕین'), '−${_m(ded)}', color: VC.red),
              const Divider(),
              _row(tr('کۆی دەستکەوت'), _m(earned + bonus - ded), bold: true),
            ],
          ),
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () => _adjust(true),
            icon: const Icon(Icons.card_giftcard, color: _green),
            label: Text(tr('پاداشت')),
          ),
          OutlinedButton.icon(
            onPressed: () => _adjust(false),
            icon: const Icon(Icons.remove_circle_outline, color: VC.red),
            label: Text(tr('بڕین')),
          ),
        ],
      ),
      for (final a in adj)
        ListTile(
          dense: true,
          leading: Text(((a['amount'] as num) >= 0) ? '🎁' : '➖', style: const TextStyle(fontSize: 18)),
          title: Text('${_m((a['amount'] as num).abs())} — ${a['reason'] ?? ''}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ManagerEditButton(ref: AccountsService.adjustments.doc(a['id'].toString()), what: 'پاداشت / بڕین', onDone: _reload),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: VC.red),
                onPressed: () => _run(() => AccountsService.deleteAdjustment(a), tr('سڕایەوە ✓')),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      Text(tr('واسڵەکانی ئەم مانگە'), style: const TextStyle(fontWeight: FontWeight.bold)),
      if (pays.isEmpty)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(tr('هیچ واسڵێک نییە'), style: const TextStyle(color: VC.muted)),
        ),
      for (final p in pays)
        Card(
          child: ListTile(
            dense: true,
            title: Text('${p['patientName'] ?? ''} — ${_m(paymentNet(p))}'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    AppStore.formatTimestamp(p['createdAt']),
                    if ((p['receiptNo'] ?? '').toString().isNotEmpty) tr('واسڵ: {0}', [p['receiptNo']]),
                    if (((p['discount'] as num?) ?? 0) > 0) tr('داشکاندن {0} ({1})', [_m(p['discount'] as num), p['discountReason'] ?? '']),
                  ].join(' · '),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      tooltip: tr('داشکاندن'),
                      icon: const Icon(Icons.local_offer, color: VC.orange),
                      onPressed: () => _discount(p),
                    ),
                    ManagerDeleteButton(
                      ref: AccountsService.payments.doc(p['id'].toString()),
                      what: 'واسڵ',
                      label: '${p['patientName'] ?? ''} — ${_m(paymentNet(p))}',
                      onDone: _reload,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }
}
