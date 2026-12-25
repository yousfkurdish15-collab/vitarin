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

class PatientCasesScreen extends StatefulWidget {
  final UserAccount account;

  const PatientCasesScreen({super.key, required this.account});

  @override
  State<PatientCasesScreen> createState() => _PatientCasesScreenState();
}

class _PatientCasesScreenState extends State<PatientCasesScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      FirebaseService.streamCasesOfPatient(widget.account.uid);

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
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(AppLocalization.get('no_cases'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 15)),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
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
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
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
                        '${AppStore.formatTimestamp(c['createdAt'])}'
                        '${visitCount > 0 ? '\n${AppLocalization.get('visits_label')}: $visitCount' : ''}'
                        '${fu != null ? '\n${followUpText(fu, visitCount)}' : ''}'
                        '${c['type'] == 'lab' && (c['labStatus'] ?? '').toString().isNotEmpty ? '\n${labStatusLabel(c['labStatus'].toString())}' : ''}',
                      ),
                      isThreeLine: visitCount > 0 || fu != null,
                      trailing: caseStatusChip(status),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
