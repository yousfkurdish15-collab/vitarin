// reports_screen.dart
// ڕاپۆرتەکانی بەڕێوەبەر: داواکارییەکان، دۆخەکان، خزمەتگوزارییەکان، پارەدان بەپێی ستاف،
// و تۆماری کردارەکانی بەڕێوەبەر (audit log).

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'app_store.dart';
import 'case_detail_screen.dart';
import 'firebase_service.dart';
import 'live_query.dart';
import 'tr.dart';
import 'manager_delete.dart';
import 'manager_edit.dart';

const Color _teal = Color(0xFF2C7A7B);

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int _days = 7;
  late Future<List<QuerySnapshot<Map<String, dynamic>>>> _future = _load();

  static Map<int, String> get _periods => {1: tr('ئەمڕۆ'), 7: tr('٧ ڕۆژ'), 30: tr('٣٠ ڕۆژ'), 365: tr('ساڵێک')};

  Future<List<QuerySnapshot<Map<String, dynamic>>>> _load() {
    final now = DateTime.now();
    final since = _days == 1 ? DateTime(now.year, now.month, now.day) : now.subtract(Duration(days: _days));
    return Future.wait([FirebaseService.casesSince(since), FirebaseService.paymentsSince(since)]);
  }

  // دەستلێدان: لیستی ئەو فایلانە ← کردنەوە یان سڕینەوە
  void _open(String title, List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ReportCasesScreen(title: title, docs: docs))).then((_) {
      if (mounted) setState(() => _future = _load());
    });
  }

  Widget _stat(String label, String value, Color color, {VoidCallback? onTap}) => Expanded(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              children: [
                Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(height: 4),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                if (onTap != null) const Icon(Icons.touch_app, size: 14, color: Colors.grey),
              ],
            ),
          ),
          ),
        ),
      );

  Widget _table(String title, Map<String, String> rows, {void Function(String key)? onTap}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
              const SizedBox(height: 6),
              if (rows.isEmpty) const Text('-', style: TextStyle(color: Colors.grey)),
              for (final e in rows.entries)
                InkWell(
                  onTap: onTap == null ? null : () => onTap(e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(e.key)),
                      Text(e.value, style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (onTap != null) const Icon(Icons.chevron_left, size: 18, color: Colors.grey),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _teal,
        title: Text(tr('ڕاپۆرتەکان')),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.manage_search),
            tooltip: tr('تۆماری کردارەکان'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuditLogScreen())),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                for (final e in _periods.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: _days == e.key,
                      selectedColor: _teal.withValues(alpha: 0.2),
                      onSelected: (_) => setState(() {
                        _days = e.key;
                        _future = _load();
                      }),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<QuerySnapshot<Map<String, dynamic>>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
                final caseDocs = snap.data![0].docs;
                final cases = caseDocs.map((d) => d.data()).toList();
                List<QueryDocumentSnapshot<Map<String, dynamic>>> where(bool Function(Map<String, dynamic>) f) =>
                    caseDocs.where((d) => f(d.data())).toList();
                final payments = snap.data![1].docs.map((d) => d.data()).toList();

                final byStatus = <String, int>{};
                final byService = <String, int>{};
                int lab = 0;
                int labPending = 0;
                for (final c in cases) {
                  final st = (c['status'] ?? CaseStatus.newCase).toString();
                  byStatus[st] = (byStatus[st] ?? 0) + 1;
                  for (final s in (c['services'] as List?) ?? const []) {
                    byService[s.toString()] = (byService[s.toString()] ?? 0) + 1;
                  }
                  if (c['type'] == 'lab') {
                    lab++;
                    if (c['labStatus'] != LabStatus.released) labPending++;
                  }
                }
                num total = 0;
                num received = 0;
                final byStaff = <String, List<num>>{};
                for (final p in payments) {
                  final t = (p['total'] as num?) ?? 0;
                  final r = (p['received'] as num?) ?? 0;
                  total += t;
                  received += r;
                  final name = (p['staffName'] ?? '-').toString();
                  final cur = byStaff[name] ?? [0, 0];
                  byStaff[name] = [cur[0] + 1, cur[1] + r];
                }
                final sortedServices = byService.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

                return ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Row(children: [
                      _stat(tr('داواکاری'), '${cases.length}', _teal, onTap: () => _open(tr('داواکاری'), caseDocs)),
                      _stat(tr('داخراو'), '${byStatus[CaseStatus.closed] ?? 0}', Colors.green,
                          onTap: () => _open(tr('داخراو'), where((c) => c['status'] == CaseStatus.closed))),
                      _stat(tr('چاوەڕوان'), '${byStatus[CaseStatus.newCase] ?? 0}', Colors.orange,
                          onTap: () => _open(tr('چاوەڕوان'), where((c) => (c['status'] ?? CaseStatus.newCase) == CaseStatus.newCase))),
                    ]),
                    Row(children: [
                      _stat(tr('کۆی گشتی (دینار)'), total.toStringAsFixed(0), Colors.blueGrey),
                      _stat(tr('وەرگیراو (دینار)'), received.toStringAsFixed(0), Colors.green),
                      _stat(tr('تاقیگە (ماوە)'), '$labPending / $lab', Colors.purple,
                          onTap: () => _open(tr('تاقیگە'), where((c) => c['type'] == 'lab'))),
                    ]),
                    _table(tr('دۆخی فایلەکان'), {
                      for (final st in [CaseStatus.newCase, CaseStatus.assigned, CaseStatus.followUp, CaseStatus.closed])
                        caseStatusLabel(st): '${byStatus[st] ?? 0}',
                    }, onTap: (label) {
                      final st = [CaseStatus.newCase, CaseStatus.assigned, CaseStatus.followUp, CaseStatus.closed]
                          .firstWhere((s) => caseStatusLabel(s) == label, orElse: () => '');
                      _open(label, where((c) => (c['status'] ?? CaseStatus.newCase) == st));
                    }),
                    _table(tr('خزمەتگوزارییەکان'), {for (final e in sortedServices) e.key: '${e.value}'},
                        onTap: (name) => _open(name, where((c) => ((c['services'] as List?) ?? const []).map((e) => e.toString()).contains(name)))),
                    _table(tr('سەردان و پارەی وەرگیراو بەپێی ستاف'), {
                      for (final e in byStaff.entries) e.key: tr('{0} سەردان · {1} د', [e.value[0], e.value[1].toStringAsFixed(0)]),
                    }),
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

class AuditLogScreen extends StatelessWidget {
  const AuditLogScreen({super.key});

  Widget _list(Stream<QuerySnapshot<Map<String, dynamic>>> Function() create, {required bool activity}) => LiveQuery(
        create: create,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final docs = snap.data!.docs;
          if (docs.isEmpty) return Center(child: Text(tr('هیچ کارێک تۆمار نەکراوە'), style: TextStyle(color: Colors.grey)));
          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final a = docs[i].data();
              final who = activity ? '👤 ${a['byName'] ?? ''}${(a['byRole'] ?? '').toString().isNotEmpty ? ' (${a['byRole']})' : ''}\n' : '';
              final details = (a['details'] ?? '').toString();
              final target = (a['caseId'] ?? a['targetId'] ?? '').toString();
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.history_edu, color: _teal),
                  title: Text((a['action'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('$who${details.isNotEmpty ? '$details\n' : ''}${AppStore.formatTimestamp(a['createdAt'])}'),
                  isThreeLine: true,
                  trailing: ManagerDeleteButton(
                    ref: docs[i].reference,
                    what: 'تۆمار',
                    label: (a['action'] ?? '').toString(),
                    log: false, edit: false,
                  ),
                  onTap: target.isEmpty ? null : () => _openTarget(context, target),
                ),
              );
            },
          );
        },
      );

  // ئەگەر تۆمارەکە پەیوەندی بە فایلێکەوە هەیە، دەیکاتەوە
  static Future<void> _openTarget(BuildContext context, String id) async {
    try {
      final c = await FirebaseService.cases.doc(id).get();
      if (!context.mounted) return;
      if (c.exists) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: id, viewer: CaseViewer.manager)));
        return;
      }
      final u = await FirebaseService.users.doc(id).get();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(u.exists ? tr('ئەمە ئەکاونتی {0}ە — لە بەشی بەکارهێنەران بیدۆزەرەوە', [u.data()?['name'] ?? '']) : tr('ئەم فایلە نەماوە (سڕاوەتەوە) یان فایل نییە')),
      ));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e]))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: _teal,
          title: Text(tr('تۆماری کارەکان')),
          centerTitle: true,
          bottom: TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: tr('هەموو کارەکان (کێ چی کرد)')), Tab(text: tr('کردارەکانی بەڕێوەبەر'))],
          ),
        ),
        body: TabBarView(children: [
          _list(FirebaseService.streamActivityLogs, activity: true),
          _list(FirebaseService.streamAuditLogs, activity: false),
        ]),
      ),
    );
  }
}

// لیستی فایلەکانی ڕاپۆرت: کردنەوە یان سڕینەوە
class ReportCasesScreen extends StatefulWidget {
  final String title;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  const ReportCasesScreen({super.key, required this.title, required this.docs});
  @override
  State<ReportCasesScreen> createState() => _ReportCasesScreenState();
}

class _ReportCasesScreenState extends State<ReportCasesScreen> {
  late final List<QueryDocumentSnapshot<Map<String, dynamic>>> _docs = [...widget.docs]
    ..sort((a, b) {
      final ta = a.data()['createdAt'], tb = b.data()['createdAt'];
      if (ta is! Timestamp) return 1;
      if (tb is! Timestamp) return -1;
      return tb.compareTo(ta);
    });
  final Set<String> _gone = {};

  @override
  Widget build(BuildContext context) {
    final list = _docs.where((d) => !_gone.contains(d.id)).toList();
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text('${widget.title} (${list.length})'), centerTitle: true),
      body: list.isEmpty
          ? Center(child: Text(tr('هیچ فایلێک نییە'), style: const TextStyle(color: Colors.grey)))
          : ListView(padding: const EdgeInsets.all(10), children: [
              for (final d in list)
                Card(
                  child: ListTile(
                    leading: Icon(d.data()['type'] == 'lab' ? Icons.science : Icons.medical_services, color: _teal),
                    title: Text((d.data()['patientName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text([
                      ((d.data()['services'] as List?) ?? const []).join('، '),
                      caseStatusLabel((d.data()['status'] ?? CaseStatus.newCase).toString()),
                      AppStore.formatTimestamp(d.data()['createdAt']),
                    ].where((x) => x.isNotEmpty).join('\n')),
                    isThreeLine: true,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.manager))),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      ManagerEditButton(ref: FirebaseService.cases.doc(d.id), what: 'فایل'),
                      IconButton(
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      tooltip: tr('سڕینەوە'),
                      onPressed: () async {
                        final name = (d.data()['patientName'] ?? '').toString();
                        if (!await confirmManagerDelete(context, tr('فایلی {0} لەگەڵ هەموو سەردان، حسابات و ئەنجامەکانی دەسڕدرێتەوە.', [name]))) return;
                        try {
                          await FirebaseService.deleteCaseCompletely(d.id, name);
                          setState(() => _gone.add(d.id));
                        } catch (e) {
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
                        }
                      },
                    ),
                    ]),
                  ),
                ),
            ]),
    );
  }
}
