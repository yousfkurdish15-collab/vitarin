import 'dart:typed_data';
import 'dart:ui' show PointerDeviceKind;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'admin_permissions_screen.dart';
import 'manager_settings_screen.dart';
import 'manager_account_screen.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'catalog.dart';
import 'catalog_editor_tab.dart';
import 'case_detail_screen.dart';
import 'patient_record_screen.dart';
import 'notifications_screen.dart';
import 'reports_screen.dart';
import 'language_button.dart';
import 'confirm_delete.dart';
import 'tr.dart';
import 'emergency_screens.dart';
import 'contact_service.dart';
import 'contact_screens.dart';

// داشبۆردی بەڕێوەبەر — هەموو داتاکان ڕاستەوخۆ لە Firestore دێن و خۆکارانە نوێ دەبنەوە.
// هەر تابێک ویجێتی خۆی هەیە و stream ـی خۆی دروست دەکات، بۆ ئەوەی کاتێک لە نێوان
// تابەکاندا دەگوازیتەوە هیچ کێشەیەک دروست نەبێت.

const Color _teal = Color(0xFF2C7A7B);

void _snack(BuildContext context, String text, {Color? color}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
}

// پیشاندانی بارکردن یان هەڵە بۆ هەر StreamBuilder ـێک (null = داتا ئامادەیە)
Widget? _streamStatus(AsyncSnapshot snapshot) {
  if (snapshot.hasError) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(tr('هەڵە لە خوێندنەوەی داتا:\n{0}', [snapshot.error]), textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
      ),
    );
  }
  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
  return null;
}

Widget _emptyText(String text) =>
    Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.grey))));

// جێبەجێکردنی کارێکی Firebase و پیشاندانی هەڵە ئەگەر شکستی هێنا
Future<bool> _run(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) _snack(context, success);
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, tr('هەڵە: {0}', [e]), color: Colors.red);
    return false;
  }
}

// هەڵبژاردنی ڕۆڵی ستاف (بۆ پەسەندکردن یان گۆڕین)
Future<String?> pickRoleDialog(BuildContext context, String name, String currentRole, {bool approving = false}) {
  String? selected = Catalog.find(Catalog.staffRoles, currentRole) != null ? currentRole : null;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(approving ? tr('پەسەندکردنی {0}', [name]) : tr('گۆڕینی ڕۆڵی {0}', [name])),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              if (approving)
                Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(tr('ڕۆڵی پێشنیارکراو پشتڕاست بکەرەوە یان بیگۆڕە:'), style: TextStyle(color: Colors.grey)),
                ),
              for (final r in Catalog.active(Catalog.staffRoles))
                RadioListTile<String>(
                  value: r.id,
                  groupValue: selected,
                  activeColor: _teal,
                  title: Text(r.name()),
                  subtitle: r.id == currentRole ? Text(tr('داواکراو')) : null,
                  onChanged: (v) => setDialogState(() => selected = v),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: selected == null ? null : () => Navigator.pop(dialogContext, selected),
            child: Text(approving ? tr('پەسەندکردن') : tr('گۆڕین'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
}

class ManagerDashboardScreen extends StatelessWidget {
  const ManagerDashboardScreen({super.key});

  static bool _swept = false;

  @override
  Widget build(BuildContext context) {
    // یاسای ١٥ خولەک: سەردانە بەسەرچووەکان بە خۆکار دادەخرێن (یەک جار لە هەر کردنەوەیەکدا)
    if (!_swept) {
      _swept = true;
      FirebaseService.sweepExpiredVisits();
    }
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final icons = <Widget>[
      IconButton(
        icon: const Icon(Icons.emergency, color: Color(0xFFFFCDD2)),
        tooltip: tr('🚨 فریاکەوتنەکان'),
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => EmergencyListScreen(byName: tr('بەڕێوەبەر'), manager: true))),
      ),
      const ChatInboxButton(),
      NotificationBell(create: FirebaseService.streamManagerNotifications, viewer: CaseViewer.manager),
      const LanguageButton(),
      IconButton(
        icon: const Icon(Icons.history_edu),
        tooltip: tr('تۆماری کارەکان (کێ چی کرد)'),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuditLogScreen())),
      ),
      IconButton(
        icon: const Icon(Icons.bar_chart),
        tooltip: tr('ڕاپۆرتەکان'),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen())),
      ),
      IconButton(
        icon: const Icon(Icons.account_balance),
        tooltip: tr('حسابات'),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManagerAccountScreen())),
      ),
      IconButton(
        icon: const Icon(Icons.settings),
        tooltip: tr('ڕێکخستنەکان'),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManagerSettingsScreen())),
      ),
    ];
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: _teal,
          // لە مۆبایلدا ٨ ئایکۆنەکە جێیان نابێتەوە: ڕیزەکە بە پەنجە ڕادەکێشرێت. لە شاشەی گەورەدا ناونیشانیش دیارە.
          title: wide ? Text(tr('داشبۆردی بەڕێوەبەر - ڤیتارین')) : _ScrollableIcons(children: icons),
          titleSpacing: wide ? null : 0,
          centerTitle: wide,
          actions: wide ? icons : null,
          bottom: TabBar(
            isScrollable: true,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.people), text: tr('داخلکراوەکان')),
              Tab(icon: Icon(Icons.how_to_reg), text: tr('پەسەندکردنی ستاف')),
              Tab(icon: Icon(Icons.assignment_ind), text: tr('فایلی سەردانەکان')),
              Tab(icon: Icon(Icons.assignment), text: tr('فایلە کەسییەکان')),
              Tab(icon: Icon(Icons.science), text: tr('فەحسەکانی تاقیگە')),
              Tab(icon: Icon(Icons.list_alt), text: tr('لیستەکان')),
            ],
          ),
        ),
        body: Column(children: [
          EmergencyBanner(create: ContactService.streamActiveEmergencies, byName: tr('بەڕێوەبەر'), manager: true),
          Expanded(
            child: TabBarView(
              children: [
                _UsersTab(),
                _StaffRequestsTab(),
                _CasesTab(),
                _PatientFilesTab(),
                _LabTestsTab(),
                CatalogEditorTab(),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

// ڕیزی ئایکۆنەکانی سەرەوە: بە پەنجە (یان ماوس) بۆ ڕاست و چەپ دەجوڵێت
class _ScrollableIcons extends StatelessWidget {
  final List<Widget> children;
  const _ScrollableIcons({required this.children});

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

// =========================================================== ١. داخلکراوەکان
class _UsersTab extends StatefulWidget {
  const _UsersTab();
  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamUsers();
  // 'active' = نەخۆش و ستافی چالاک، 'archive' = سڕاوە و بلۆککراو (فایلەکانیان هەڵگیراون)
  String _filter = 'active';

  void _confirmBlock(UserAccount u) {
    final unblock = u.blocked;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(unblock ? tr('لابردنی بلۆک') : tr('بلۆککردنی هەمیشەیی')),
        content: Text(
          unblock
              ? tr('بلۆکی ({0}) لاببرێت؟ دەتوانێت دووبارە بچێتە ژوورەوە.', [u.name])
              : tr('ئایا دڵنیای لە بلۆککردنی ({0}) و ژمارە ({1})؟\n\nناتوانێت بچێتە ژوورەوە یان بەو ناو و ژمارەیە ئەکاونتی نوێ دروست بکات.\n📁 فایلەکانی بۆ ماوەی ٣ ساڵ لە ئەرشیفدا دەمێننەوە.', [u.name, u.phone]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: unblock ? Colors.green : Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              _run(context, () => unblock ? FirebaseService.unblockUser(u) : FirebaseService.blockUser(u),
                  success: unblock ? tr('بلۆکی {0} لابرا ✓', [u.name]) : tr('{0} بلۆک کرا ✕', [u.name]));
            },
            child: Text(unblock ? tr('لابردنی بلۆک') : tr('بلۆککردن'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final status = _streamStatus(snapshot);
        if (status != null) return status;
        final all = snapshot.data!.docs
            .map((d) => UserAccount.fromMap(d.id, d.data()))
            .where((u) => u.role == 'patient' || (u.role == 'staff' && u.status == 'approved'))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        final users = all.where((u) => _filter == 'archive' ? (u.deleted || u.blocked) : !(u.deleted || u.blocked)).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(tr('چالاک')),
                    selected: _filter == 'active',
                    selectedColor: _teal.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => _filter = 'active'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(tr('ئەرشیف (سڕاوە/بلۆک)')),
                    selected: _filter == 'archive',
                    selectedColor: _teal.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => _filter = 'archive'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: users.isEmpty
                  ? _emptyText(_filter == 'archive' ? tr('ئەرشیف بەتاڵە') : tr('هیچ بەکارهێنەرێک تۆمار نەکراوە'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        final u = users[index];
                        final isPatient = u.role == 'patient';
                        final tags = <String>[
                          if (u.deleted) tr('ئەکاونتی سڕیوەتەوە'),
                          if (u.blocked) tr('بلۆک کراوە'),
                        ];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: Icon(isPatient ? Icons.person : Icons.badge, color: _teal),
                            title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              tr('جۆر: {0}\nمۆبایل: {1}{2}', [isPatient ? tr('نەخۆش') : Catalog.nameOf(Catalog.staffRoles, u.staffRole), u.phone, tags.isEmpty ? '' : '\n${tags.join(' · ')}']),
                            ),
                            isThreeLine: true,
                            // نەخۆش: کردنەوەی ئەرشیفی تەواو (سەردانەکان و فایلەکان)
                            onTap: isPatient
                                ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientRecordScreen(patient: u)))
                                : null,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!isPatient)
                                  IconButton(
                                    icon: const Icon(Icons.swap_horiz, color: Colors.blueGrey),
                                    tooltip: tr('گۆڕینی ڕۆڵ'),
                                    onPressed: () async {
                                      final role = await pickRoleDialog(context, u.name, u.staffRole);
                                      if (role == null || role == u.staffRole || !context.mounted) return;
                                      _run(context, () => FirebaseService.changeStaffRole(u.uid, role, u.name), success: tr('ڕۆڵ گۆڕدرا ✓'));
                                    },
                                  ),
                                if (!isPatient)
                                  IconButton(
                                    icon: const Icon(Icons.admin_panel_settings, color: _teal),
                                    tooltip: tr('بەڕێوەبردنی دەسەڵاتەکان'),
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => AdminPermissionsScreen(staffUid: u.uid, adminName: u.name)),
                                    ),
                                  ),
                                if (isPatient)
                                  IconButton(
                                    icon: const Icon(Icons.folder_open, color: Colors.green),
                                    tooltip: tr('ئەرشیفی نەخۆش'),
                                    onPressed: () => Navigator.push(
                                        context, MaterialPageRoute(builder: (_) => PatientRecordScreen(patient: u))),
                                  ),
                                if (!u.deleted)
                                  IconButton(
                                    icon: Icon(u.blocked ? Icons.lock_open : Icons.block, color: u.blocked ? Colors.green : Colors.red),
                                    tooltip: u.blocked ? tr('لابردنی بلۆک') : tr('بلۆککردن'),
                                    onPressed: () => _confirmBlock(u),
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.delete_forever, color: Colors.red),
                                  tooltip: tr('سڕینەوە'),
                                  onPressed: () async {
                                    final ok = await confirmDelete(context,
                                        title: tr('سڕینەوەی {0}', [u.name]),
                                        body: isPatient
                                            ? tr('ئەکاونتی ئەم نەخۆشە لەگەڵ هەموو فایلی سەردان، حسابات و فایلە کەسییەکانی دەسڕدرێتەوە.')
                                            : tr('ئەکاونتی ئەم ستافە دەسڕدرێتەوە (ئەو فایلانەی کاری تێدا کردووە دەمێنن).'));
                                    if (!ok || !context.mounted) return;
                                    _run(context, () => FirebaseService.deleteUserCompletely(u, withData: isPatient), success: tr('{0} سڕایەوە', [u.name]));
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

// =========================================================== ٢. پەسەندکردنی ستاف
class _StaffRequestsTab extends StatefulWidget {
  const _StaffRequestsTab();
  @override
  State<_StaffRequestsTab> createState() => _StaffRequestsTabState();
}

class _StaffRequestsTabState extends State<_StaffRequestsTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamUsers();


  void _confirmReject(UserAccount u) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('ڕەتکردنەوەی داواکاری')),
        content: Text(tr('دڵنیای لە ڕەتکردنەوەی داواکاریی {0}؟', [u.name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              _run(context, () => FirebaseService.rejectStaff(u.uid, u.name), success: tr('داواکارییەکەی {0} ڕەتکرایەوە ✕', [u.name]));
            },
            child: Text(tr('ڕەتکردنەوە'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final status = _streamStatus(snapshot);
        if (status != null) return status;
        final pending = snapshot.data!.docs
            .where((d) => d.data()['role'] == 'staff' && d.data()['status'] == 'pending')
            .toList();
        if (pending.isEmpty) return _emptyText(tr('هیچ داواکارییەکی چاوەڕوانکراوی ستاف نییە'));

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: pending.length,
          itemBuilder: (context, index) {
            final doc = pending[index];
            final u = UserAccount.fromMap(doc.id, doc.data());
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              elevation: 3,
              child: ListTile(
                title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  tr('ڕۆڵی داواکراو: {0}\nمۆبایل: {1} · تەمەن: {2}\nشوێن: {3}', [Catalog.nameOf(Catalog.staffRoles, u.staffRole), u.phone, u.age, u.address]),
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(Icons.check_circle, color: Colors.green, size: 30),
                      tooltip: tr('پەسەند'),
                      // بەڕێوەبەر ڕۆڵی پێشنیارکراو پشتڕاست دەکاتەوە یان دەیگۆڕێت
                      onPressed: () async {
                        final role = await pickRoleDialog(context, u.name, u.staffRole, approving: true);
                        if (role == null || !context.mounted) return;
                        _run(context, () => FirebaseService.approveStaff(u.uid, role, u.name), success: tr('داواکارییەکەی {0} پەسەند کرا ✓', [u.name]));
                      },
                    ),
                    IconButton(
                      icon: Icon(Icons.cancel, color: Colors.red, size: 30),
                      tooltip: tr('ڕەتکردنەوە'),
                      onPressed: () => _confirmReject(u),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// =========================================================== ٣. فایلی سەردانەکان
// هەر داواکارییەکی نەخۆش فایلێکی سەردانی خۆکارانە هەیە. لێرە بەپێی دۆخ ڕیز دەکرێن.
class _CasesTab extends StatefulWidget {
  _CasesTab();
  @override
  State<_CasesTab> createState() => _CasesTabState();
}

class _CasesTabState extends State<_CasesTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamAllCases();
  String _filter = CaseStatus.newCase;

  static Map<String, String> get _filters => {
    CaseStatus.newCase: tr('نوێ'),
    CaseStatus.assigned: tr('لە سەرداندا'),
    CaseStatus.followUp: tr('بەدواداچوون'),
    CaseStatus.closed: tr('داخراو'),
  };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final status = _streamStatus(snapshot);
        if (status != null) return status;
        final all = snapshot.data!.docs;
        final counts = <String, int>{};
        for (final d in all) {
          final st = (d.data()['status'] ?? CaseStatus.newCase).toString();
          counts[st] = (counts[st] ?? 0) + 1;
        }
        final docs = all.where((d) => (d.data()['status'] ?? CaseStatus.newCase) == _filter).toList();

        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  for (final e in _filters.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text('${e.value} (${counts[e.key] ?? 0})'),
                        selected: _filter == e.key,
                        selectedColor: caseStatusColor(e.key).withValues(alpha: 0.2),
                        onSelected: (_) => setState(() => _filter = e.key),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: docs.isEmpty
                  ? _emptyText(tr('هیچ فایلێک لەم بەشەدا نییە'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final d = docs[index];
                        final c = d.data();
                        final visitCount = (c['visitCount'] as num?)?.toInt() ?? 0;
                        final fu = asStringMap(c['followUp']);
                        return Card(
                          elevation: 3,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.manager)),
                            ),
                            leading: Icon(c['type'] == 'lab' ? Icons.science : Icons.medical_services, color: _teal),
                            title: Text('${c['patientName']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              '${c['service']}\n'
                              '${AppStore.formatTimestamp(c['createdAt'])}'
                              '${(c['assignedStaffName'] ?? '').toString().isNotEmpty ? ' · ${c['assignedStaffName']}' : ''}'
                              '${fu != null ? '\n${followUpText(fu, visitCount)}' : ''}',
                            ),
                            isThreeLine: true,
                            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

// =========================================================== ٤. فایلی نەخۆش
class _PatientFilesTab extends StatefulWidget {
  const _PatientFilesTab();
  @override
  State<_PatientFilesTab> createState() => _PatientFilesTabState();
}

class _PatientFilesTabState extends State<_PatientFilesTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamAllFiles();

  void _showImage(Uint8List bytes) {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        child: InteractiveViewer(child: Image.memory(bytes)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final status = _streamStatus(snapshot);
        if (status != null) return status;
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return _emptyText(tr('هێشتا هیچ فایلێک لەلایەن نەخۆشەوە نەسەیڤ کراوە.'));

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final f = docs[index].data();
            final image = f['image'];
            final Uint8List? bytes = image is Blob ? image.bytes : null;
            final note = (f['note'] ?? '').toString();
            return Card(
              child: ListTile(
                title: Text(tr('نەخۆش: {0}', [f['patientName']])),
                subtitle: Text(
                  tr('مۆبایل: {0}\nفایل: {1}\nکات: {2}{3}', [f['phone'], note.isEmpty ? '📷' : note, AppStore.formatTimestamp(f['createdAt']), f['hiddenByPatient'] == true ? '\n${tr('(نەخۆش لە لیستی خۆی لایبردووە)')}' : '']),
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    bytes == null
                        ? const Icon(Icons.folder_shared, color: _teal)
                        : GestureDetector(
                            onTap: () => _showImage(bytes),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.memory(bytes, width: 48, height: 48, fit: BoxFit.cover),
                            ),
                          ),
                    IconButton(
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      tooltip: tr('سڕینەوە'),
                      onPressed: () async {
                        final ok = await confirmDelete(context, title: tr('سڕینەوەی فایل'), body: tr('فایلی {0} دەسڕدرێتەوە.', [f['patientName']]));
                        if (!ok || !context.mounted) return;
                        _run(context, () => FirebaseService.deletePatientFile(docs[index].id, (f['patientName'] ?? '').toString()), success: tr('فایلەکە سڕایەوە'));
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// =========================================================== ٥. فەحسەکانی تاقیگە
class _LabTestsTab extends StatefulWidget {
  const _LabTestsTab();
  @override
  State<_LabTestsTab> createState() => _LabTestsTabState();
}

class _LabTestsTabState extends State<_LabTestsTab> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _testsStream = FirebaseService.streamLabTests();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _pricesStream = FirebaseService.streamLabPrices();

  // گۆڕینی نرخی فەحس (نرخەکان hard-code نین)
  void _editPrice(String id, String name, num current) {
    final controller = TextEditingController(text: current.toStringAsFixed(0));
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('نرخی: {0}', [name])),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr('نرخ بە دینار'), border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: () {
              final price = double.tryParse(AppStore.normalizeDigits(controller.text));
              if (price == null || price < 0) return;
              Navigator.pop(dialogContext);
              _run(this.context, () => FirebaseService.updateLabPrice(id, name, price), success: tr('نرخ گۆڕدرا ✓'));
            },
            child: Text(tr('پاشەکەوتکردن'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _addDialog(List<String> existingNames) {
    final nameController = TextEditingController();
    final priceController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('زیادکردنی فەحسی تاقیگە و دیاریکردنی نرخ')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(labelText: tr('ناوی فەحس (بۆ نموونە: Lipid Profile)'), border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('نرخ بە دینار (نهێنی بۆ بەڕێوەبەر)'), border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: () {
              final testName = nameController.text.trim();
              // ژمارەی کوردی (١٥٠٠٠) و فاریزە (15,000) قبوڵ دەکرێن
              final double? price = double.tryParse(AppStore.normalizeDigits(priceController.text));
              final bool exists = existingNames.contains(testName);
              if (testName.isEmpty || price == null || price < 0 || exists) {
                _snack(context, exists ? tr('ئەم فەحسە پێشتر هەیە') : tr('تکایە ناو و نرخێکی دروست بنووسە'), color: Colors.orange);
                return;
              }
              Navigator.pop(dialogContext);
              _run(this.context, () => FirebaseService.addLabTest(testName, price),
                  success: tr('فەحسی نوێ و نرخەکەی بە سەرکەوتوویی زیاد کرا ✓'));
            },
            child: Text(tr('پاشەکەوتکردن'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _testsStream,
      builder: (context, testsSnap) {
        final status = _streamStatus(testsSnap);
        if (status != null) return status;
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _pricesStream,
          builder: (context, pricesSnap) {
            final status2 = _streamStatus(pricesSnap);
            if (status2 != null) return status2;
            final prices = {
              for (final d in pricesSnap.data!.docs) d.id: (d.data()['price'] as num?) ?? 0,
            };
            final tests = testsSnap.data!.docs;
            final names = tests.map((d) => (d.data()['name'] ?? '').toString()).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: ElevatedButton.icon(
                    onPressed: () => _addDialog(names),
                    icon: const Icon(Icons.add_chart, color: Colors.white),
                    label: Text(tr('زیادکردنی فەحسی نوێ و دیاریکردنی نرخ'), style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 48)),
                  ),
                ),
                Expanded(
                  child: tests.isEmpty
                      ? _emptyText(tr('هیچ فەحسێک لە تاقیگەدا نییە'))
                      : ListView.builder(
                          itemCount: tests.length,
                          itemBuilder: (context, index) {
                            final t = tests[index];
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: ListTile(
                                leading: const Icon(Icons.science, color: _teal),
                                title: Text(names[index], style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(tr('نرخ: {0} دینار', [(prices[t.id] ?? 0).toStringAsFixed(0)])),
                                onTap: () => _editPrice(t.id, names[index], prices[t.id] ?? 0),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () => _run(context, () => FirebaseService.deleteLabTest(t.id, names[index])),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
