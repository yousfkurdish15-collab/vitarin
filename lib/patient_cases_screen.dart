// patient_cases_screen.dart
// تابی «سەردانەکانم» لای نەخۆش: هەموو داواکارییەکانی و فایلی سەردانەکانیان.
// فایلەکان هەمیشە لای نەخۆش کراوەن (بۆ بینین) و تا ٣ ساڵ هەڵدەگیرێن.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'case_detail_screen.dart';
import 'firebase_service.dart';
import 'notifications_screen.dart';
import 'patient_extras.dart';
import 'tr.dart';
import 'resident_service.dart';

class PatientCasesScreen extends StatefulWidget {
  final UserAccount account;

  const PatientCasesScreen({super.key, required this.account});

  @override
  State<PatientCasesScreen> createState() => _PatientCasesScreenState();
}

class _PatientCasesScreenState extends State<PatientCasesScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      FirebaseService.streamCasesOfPatient(widget.account.uid);

  void _snack(String t, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

  Future<void> _cancel(String id, Map<String, dynamic> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('هەڵوەشاندنەوەی داواکاری')),
        content: Text(tr('دڵنیایت دەتەوێت ئەم داواکارییە هەڵبوەشێنیتەوە؟')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('نەخێر'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dc, true),
            child: Text(tr('بەڵێ، هەڵیبوەشێنەوە'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FirebaseService.cancelMyRequest(id, (c['patientName'] ?? '').toString());
      if (mounted) _snack(tr('داواکارییەکە هەڵوەشێنرایەوە'), Colors.green);
    } catch (e) {
      // ئەگەر لەم کاتەدا بەڕێوەبەر ستافی ناردبێت، یاساکان ڕێگە نادەن
      if (mounted) _snack(tr('ناتوانرێت: بەڕێوەبەر پێشتر ستافی ناردووە.'), Colors.red);
    }
  }

  Future<void> _changeTime(String id, Map<String, dynamic> c) async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: now, firstDate: DateTime(now.year, now.month, now.day), lastDate: now.add(const Duration(days: 60)));
    if (d == null || !mounted) return;
    final h = await showDialog<int>(
      context: context,
      builder: (dc) => SimpleDialog(
        title: Text(AppLocalization.get('pick_hour')),
        children: [
          SizedBox(
            width: 300,
            height: 320,
            child: GridView.count(
              crossAxisCount: 4,
              padding: const EdgeInsets.all(8),
              children: [
                for (var x = 7; x <= 23; x++)
                  TextButton(onPressed: () => Navigator.pop(dc, x), child: Text('${x.toString().padLeft(2, '0')}:00')),
              ],
            ),
          ),
        ],
      ),
    );
    if (h == null) return;
    try {
      await FirebaseService.changeMyRequestTime(id, (c['patientName'] ?? '').toString(), d, h);
      if (mounted) _snack(tr('کاتەکە گۆڕدرا ✓'), Colors.green);
    } catch (e) {
      if (mounted) _snack(tr('ناتوانرێت: بەڕێوەبەر پێشتر ستافی ناردووە.'), Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: Text(AppLocalization.get('my_visits')),
        centerTitle: true,
        actions: [
          // ئاگادارکردنەوەکانی نەخۆش (ستاف قبوڵی کرد، ئەنجامی تاقیگە ئامادەیە...)
          NotificationBell(
            create: () => FirebaseService.streamMyNotifications(widget.account.uid),
            viewer: CaseViewer.patient,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('${AppLocalization.get('generic_error')}\n${snapshot.error}', textAlign: TextAlign.center));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF2C7A7B)));
          }
          // نوێترین لە سەرەوە (ڕیزکردن لێرە، بۆ ئەوەی index ـی تایبەت پێویست نەبێت)
          final docs = [...snapshot.data!.docs]
            ..sort((a, b) {
              final ta = a.data()['createdAt'];
              final tb = b.data()['createdAt'];
              if (ta is! Timestamp) return -1;
              if (tb is! Timestamp) return 1;
              return tb.compareTo(ta);
            });

          if (docs.isEmpty) {
            return ListView(children: [TodayMedicinesCard(patientUid: widget.account.uid), const SizedBox(height: 40), Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(AppLocalization.get('no_cases'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 15)),
              ),
            )]);
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              TodayMedicinesCard(patientUid: widget.account.uid),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(AppLocalization.get('retention_note'), style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ),
              for (final d in docs)
                Builder(builder: (context) {
                  final c = d.data();
                  final status = (c['status'] ?? CaseStatus.newCase).toString();
                  final visitCount = (c['visitCount'] as num?)?.toInt() ?? 0;
                  final fu = asStringMap(c['followUp']);
                  final editable = status == CaseStatus.newCase && (c['assignedStaffUid'] ?? '').toString().isEmpty;
                  final onWay = status == CaseStatus.assigned &&
                      (c['acceptedVisitId'] ?? '').toString().isNotEmpty &&
                      c['acceptedVisitId'] == c['currentVisitId'];
                  final forOther = (c['relation'] ?? 'self') != 'self';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Column(children: [
                    ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.patient)),
                      ),
                      leading: Icon(
                        c['type'] == 'lab' ? Icons.science : Icons.medical_services,
                        color: const Color(0xFF2C7A7B),
                      ),
                      title: Text((c['service'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${forOther ? '${tr('بۆ: {0}', ['${c['patientName'] ?? ''} (${relationLabel((c['relation'] ?? '').toString())})'])}\n' : ''}'
                        '${c['cancelledByPatient'] == true ? '${tr('❌ هەڵتوەشاندەوە')}\n' : ''}'
                        '${AppStore.formatTimestamp(c['createdAt'])}'
                        '${c['requestedDate'] != null && editable ? '\n${tr('کاتی داواکراو: {0} · {1}:00', [AppStore.formatDay(c['requestedDate']), (c['requestedHour'] ?? '').toString().padLeft(2, '0')])}' : ''}'
                        '${visitCount > 0 ? '\n${AppLocalization.get('visits_label')}: $visitCount' : ''}'
                        '${fu != null ? '\n${followUpText(fu, visitCount)}' : ''}'
                        '${c['type'] == 'lab' && (c['labStatus'] ?? '').toString().isNotEmpty ? '\n${labStatusLabel(c['labStatus'].toString())}' : ''}',
                      ),
                      isThreeLine: true,
                      trailing: caseStatusChip(status),
                    ),
                    // پەرستار قبوڵی کرد ← نەخۆش ناوی سیانی دەبینێت (بێ وێنە)
                    if (onWay)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFFE6FFFA), borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          c['readyNow'] == false && c['readyAt'] is Timestamp
                              ? tr('👩‍⚕️ {0} قبوڵی کرد · کاتی گەیشتن: {1}', [_staffLabel(c), AppStore.formatTimestamp(c['readyAt'])])
                              : tr('👩‍⚕️ {0} قبوڵی کرد و لە ڕێگایە بۆ لات', [_staffLabel(c)]),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B)),
                        ),
                      ),
                    // پێش ناردنی ستاف: هەڵوەشاندنەوە یان گۆڕینی کات
                    if (editable)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                        child: Row(children: [
                          TextButton.icon(
                            onPressed: () => _changeTime(d.id, c),
                            icon: const Icon(Icons.schedule, size: 18),
                            label: Text(tr('گۆڕینی کات')),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => _cancel(d.id, c),
                            icon: const Icon(Icons.cancel_outlined, size: 18, color: Colors.red),
                            label: Text(tr('هەڵوەشاندنەوە'), style: const TextStyle(color: Colors.red)),
                          ),
                        ]),
                      ),
                    ]),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

// دکتۆری خولاوە: ناوەکەی بە «د.» تەنها کاتێک بەڕێوەبەر بۆ نەخۆشی کردبێتەوە (بێ وێنە)
String _staffLabel(Map<String, dynamic> c) {
  final name = (c['assignedStaffName'] ?? '').toString();
  return ResidentService.forPatients.value && c['assignedStaffRole'] == ResidentService.role ? tr('د. {0}', [name]) : name;
}
