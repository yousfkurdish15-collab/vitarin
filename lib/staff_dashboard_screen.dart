// staff_dashboard_screen.dart
// بەشی ستاف (پەرستار، دکتۆر، تاقیگە، ئادمین):
//   داواکارییەکانم: ئەو فایلانەی بەڕێوەبەر ئێستا بۆی ناردوون (قبوڵکردن/ڕەتکردنەوە لە ماوەی ٢٠ خولەک)
//   تاقیگە:         ئەو نموونانەی بۆ تاقیکردنەوە نێردراون (بۆ ستافی تاقیگە)
//   ئادمین:         پێداچوونەوەی سنووردار و ئەرشیف، تەنها ئەگەر بەڕێوەبەر ڕێگەی دابێت

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'language_button.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'case_detail_screen.dart';
import 'firebase_service.dart';
import 'live_query.dart';
import 'notifications_screen.dart';
import 'patient_record_screen.dart';
import 'tr.dart';
import 'emergency_screens.dart';
import 'contact_service.dart';
import 'care_service.dart';
import 'care_screens.dart';
import 'patient_private_screens.dart';

const Color _teal = Color(0xFF2C7A7B);

class StaffDashboardScreen extends StatefulWidget {
  final UserAccount account;

  const StaffDashboardScreen({super.key, required this.account});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _permStream = FirebaseService.streamPermissions(widget.account.uid);

  @override
  void initState() {
    super.initState();
    // یاسای ١٥ خولەک: سەردانی بەسەرچوو بە خۆکار دادەخرێت
    FirebaseService.sweepExpiredVisits(staffUid: widget.account.uid);
  }

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _lateStream = FirebaseService.streamMyPendingLateNotes(widget.account.uid);

  // فایلە داخراوە خۆکارەکان: ستاف دەبێت هۆکاری دانەخستن بنووسێت
  Widget _lateNotesBanner() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _lateStream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? const [];
          if (docs.isEmpty) return const SizedBox.shrink();
          return Container(
            width: double.infinity,
            color: Colors.red.shade50,
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                for (final d in docs)
                  Card(
                    color: Colors.white,
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber, color: Colors.red),
                      title: Text(tr('فایلی {0} بە خۆکار داخرا', [d.data()['patientName'] ?? ''])),
                      subtitle: Text(tr('{0} خولەک دوای واسڵ دانەخرا. تکایە هۆکارەکەی بنووسە (پێویستە).', [FirebaseService.closeMinutes])),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () => _lateReasonDialog(d.id, (d.data()['patientName'] ?? '').toString()),
                        child: Text(tr('نووسین'), style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );

  void _lateReasonDialog(String visitId, String patientName) {
    final c = TextEditingController();
    String? error;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(tr('هۆکاری دانەخستنی فایلی {0}', [patientName])),
          content: TextField(
            controller: c,
            maxLines: 3,
            decoration: InputDecoration(labelText: tr('بۆچی فایلەکەت لە کاتی خۆیدا دانەخست؟'), errorText: error, border: const OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: () async {
                if (c.text.trim().length < 3) {
                  setD(() => error = tr('تکایە هۆکارەکە بنووسە'));
                  return;
                }
                try {
                  await FirebaseService.answerLateNote(visitId, c.text.trim(), patientName);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  setD(() => error = tr('هەڵە: {0}', [e]));
                }
              },
              child: Text(tr('ناردن'), style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  bool get _isAdminRole => widget.account.staffRole == Catalog.roleAdmin;
  bool get _isLabRole => widget.account.staffRole == Catalog.roleLab;

  void _logout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('دەرچوون')),
        content: Text(tr('ئایا دڵنیایت لە دەرچوون؟')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(dialogContext);
              await FirebaseService.signOut();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeScreen()), (route) => false);
            },
            child: Text(tr('دەرچوون'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _caseList(Stream<QuerySnapshot<Map<String, dynamic>>> Function() create, {required bool lab}) {
    return LiveQuery(
      create: create,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(tr('هەڵە:\n{0}', [snapshot.error]), textAlign: TextAlign.center)));
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
        var docs = snapshot.data!.docs;
        if (lab) {
          // تەنها ئەوانەی چاوەڕێی ئەنجامن
          docs = docs.where((d) => d.data()['labStatus'] == LabStatus.approvedForLab).toList();
        }
        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                lab ? tr('هیچ نموونەیەکی تاقیگە چاوەڕێی تۆ نییە.') : tr('ئێستا هیچ سەردانێکت بۆ نەنێردراوە.\nکاتێک بەڕێوەبەر نەخۆشێکت بۆ دەنێرێت، لێرە دەردەکەوێت.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 15),
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final d = docs[index];
            final c = d.data();
            final visitCount = (c['visitCount'] as num?)?.toInt() ?? 0;
            final fu = asStringMap(c['followUp']);
            final when = c['requestedDate'] != null
                ? '${AppStore.formatDay(c['requestedDate'])} · ${(c['requestedHour'] ?? '').toString().padLeft(2, '0')}:00'
                : '';
            return Card(
              elevation: 3,
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.staff, staffAccount: widget.account)),
                ),
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFE6FFFA),
                  child: Icon(lab ? Icons.science : Icons.home_work_outlined, color: _teal),
                ),
                title: Text('${c['patientName']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  '${c['service']}\n'
                  '${lab ? labStatusLabel((c['labStatus'] ?? '').toString()) : '${tr('سەردانی ژمارە {0}', [visitCount + 1])}${when.isNotEmpty ? ' · $when' : ''}'}'
                  '${!lab && fu != null ? '\n${followUpText(fu, visitCount)}' : ''}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              ),
            );
          },
        );
      },
    );
  }

  // ئادمین: پێداچوونەوەی تۆمارکردن — تەنها ناو، شوێن، تەمەن و مۆبایل (بەپێی بەڵگەنامە)
  Widget _reviewsTab() {
    return LiveQuery(
      create: FirebaseService.streamPendingReviews,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
        final docs = snap.data!.docs;
        if (docs.isEmpty) return Center(child: Text(tr('هیچ داواکارییەکی چاوەڕوان نییە'), style: TextStyle(color: Colors.grey)));
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(tr('پەسەندکردن تەنها لەلایەن بەڕێوەبەرەوە دەکرێت.'), style: TextStyle(color: Colors.grey, fontSize: 12)),
            for (final d in docs)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person_search, color: _teal),
                  title: Text('${d.data()['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    tr('شوێن: {0}\nتەمەن: {1} · مۆبایل: {2}', [d.data()['address'] ?? '-', d.data()['age'] ?? '-', d.data()['phone'] ?? '-']),
                  ),
                  isThreeLine: true,
                ),
              ),
          ],
        );
      },
    );
  }

  // ئادمین: ئەرشیفی نەخۆشەکان (ئەگەر بەڕێوەبەر ڕێگەی دابێت)
  Widget _archiveTab() {
    return LiveQuery(
      create: () => FirebaseService.users.where('role', isEqualTo: 'patient').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
        final patients = snap.data!.docs.map((d) => UserAccount.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        if (patients.isEmpty) return Center(child: Text(tr('هیچ نەخۆشێک نییە'), style: TextStyle(color: Colors.grey)));
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final p in patients)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.folder_shared, color: _teal),
                  title: Text(p.name),
                  subtitle: Text('${p.phone}${p.deleted ? ' · ${tr('ئەکاونتی سڕیوەتەوە')}' : ''}${p.blocked ? ' · ${tr('بلۆک کراوە')}' : ''}'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PatientRecordScreen(patient: p, viewer: CaseViewer.admin)),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleName = Catalog.nameOf(Catalog.staffRoles, widget.account.staffRole);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _permStream,
      builder: (context, permSnap) {
        final perms = permSnap.data?.data() ?? const <String, dynamic>{};
        final tabs = <Tab>[Tab(icon: Icon(Icons.assignment_ind), text: tr('داواکارییەکانم'))];
        final views = <Widget>[_caseList(() => FirebaseService.streamCasesAssignedTo(widget.account.uid), lab: false)];
        if (widget.account.staffRole == CareService.roleSpecialist) {
          tabs.add(Tab(icon: Icon(Icons.medical_information), text: tr('فایلە پەیوەستەکانم')));
          views.add(DoctorCasesList(account: widget.account));
        }
        if (_isLabRole) {
          tabs.add(Tab(icon: Icon(Icons.science), text: tr('تاقیگە')));
          views.add(_caseList(() => FirebaseService.streamLabCasesOf(widget.account.uid), lab: true));
        }
        if (_isAdminRole && perms['canViewRegistrations'] == true) {
          tabs.add(Tab(icon: Icon(Icons.how_to_reg), text: tr('تۆمارکردن')));
          views.add(_reviewsTab());
        }
        if (_isAdminRole && perms['canViewArchive'] == true) {
          tabs.add(Tab(icon: Icon(Icons.inventory_2), text: tr('ئەرشیف')));
          views.add(_archiveTab());
        }

        return DefaultTabController(
          key: ValueKey(tabs.length),
          length: tabs.length,
          child: Scaffold(
            backgroundColor: const Color(0xFFF8F9FA),
            appBar: AppBar(
              backgroundColor: _teal,
              title: Text('${widget.account.name} · $roleName', style: const TextStyle(fontSize: 16)),
              centerTitle: true,
              actions: [
                NotificationBell(
                  create: () => FirebaseService.streamMyNotifications(widget.account.uid),
                  viewer: CaseViewer.staff,
                  staffAccount: widget.account,
                ),
                if (_isAdminRole)
                  IconButton(
                    icon: const Icon(Icons.emergency, color: Color(0xFFFFCDD2)),
                    tooltip: tr('🚨 فریاکەوتنەکان'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => EmergencyListScreen(byName: widget.account.name, manager: false))),
                  ),
                if (!_isAdminRole) StaffDutyButton(account: widget.account),
                IconButton(
                  icon: const Icon(Icons.account_circle),
                  tooltip: tr('پڕۆفایلی من'),
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => StaffProfileScreen(account: widget.account, roleName: roleName))),
                ),
                const LanguageButton(),
                IconButton(icon: const Icon(Icons.logout), tooltip: tr('دەرچوون'), onPressed: _logout),
              ],
              bottom: tabs.length > 1
                  ? TabBar(
                      isScrollable: tabs.length > 3,
                      indicatorColor: Colors.white,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white70,
                      tabs: tabs,
                    )
                  : null,
            ),
            body: Column(
              children: [
                if (_isAdminRole) EmergencyBanner(create: ContactService.streamActiveEmergencies, byName: widget.account.name),
                EmergencyBanner(create: () => ContactService.streamStaffEmergencies(widget.account.uid), staff: widget.account),
                _lateNotesBanner(),
                Expanded(child: tabs.length > 1 ? TabBarView(children: views) : views.first),
              ],
            ),
          ),
        );
      },
    );
  }
}
