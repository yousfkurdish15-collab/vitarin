// patient_record_screen.dart
// ئەرشیفی تەواوی نەخۆشێک لای بەڕێوەبەر: زانیاری، هەموو فایلی سەردانەکان و فایلە کەسییەکان.
// ئەمە بۆ نەخۆشی سڕاوە یان بلۆککراویش کار دەکات، چونکە داتاکان تا ٣ ساڵ دەمێننەوە.

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'case_detail_screen.dart';
import 'firebase_service.dart';
import 'live_query.dart';

const Color _teal = Color(0xFF2C7A7B);

int _byCreatedDesc(QueryDocumentSnapshot<Map<String, dynamic>> a, QueryDocumentSnapshot<Map<String, dynamic>> b) {
  final ta = a.data()['createdAt'];
  final tb = b.data()['createdAt'];
  if (ta is! Timestamp) return -1;
  if (tb is! Timestamp) return 1;
  return tb.compareTo(ta);
}

class PatientRecordScreen extends StatefulWidget {
  final UserAccount patient;
  final CaseViewer viewer; // بەڕێوەبەر، یان ئادمینی ڕێگەپێدراو (تەنها بینین)

  const PatientRecordScreen({super.key, required this.patient, this.viewer = CaseViewer.manager});

  @override
  State<PatientRecordScreen> createState() => _PatientRecordScreenState();
}

class _PatientRecordScreenState extends State<PatientRecordScreen> {

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text('$label: ${value.isEmpty ? '-' : value}'),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.patient;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: _teal,
          title: Text(p.name),
          centerTitle: true,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'فایلی سەردانەکان'),
              Tab(text: 'فایلە کەسییەکان'),
            ],
          ),
        ),
        body: Column(
          children: [
            Card(
              margin: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.deleted)
                      const Text('⚠️ نەخۆش ئەکاونتەکەی سڕیوەتەوە — فایلەکانی وەک ئەرشیف هەڵگیراون',
                          style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                    if (p.blocked)
                      const Text('⛔ ئەم نەخۆشە بلۆک کراوە', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    _info('مۆبایل', p.phone),
                    _info('تەمەن', p.age),
                    _info('ڕەگەز', AppLocalization.get(p.gender)),
                    _info('گرووپی خوێن', p.bloodGroup),
                    _info('ناونیشان', p.address),
                    _info('نەخۆشی درێژخایەن',
                        p.chronicDiseases.map((d) => Catalog.nameOf(Catalog.diseases, d, 'ku')).join('، ')),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  // ---------------- فایلی سەردانەکان
                  LiveQuery(
                    create: () => FirebaseService.streamCasesOfPatient(p.uid),
                    builder: (context, snap) {
                      if (snap.hasError) return Center(child: Text('هەڵە: ${snap.error}'));
                      if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
                      final docs = [...snap.data!.docs]..sort(_byCreatedDesc);
                      if (docs.isEmpty) return const Center(child: Text('هیچ فایلێکی سەردان نییە', style: TextStyle(color: Colors.grey)));
                      return ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final d in docs)
                            Card(
                              child: ListTile(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: widget.viewer)),
                                ),
                                title: Text((d.data()['service'] ?? '').toString()),
                                subtitle: Text(
                                  '${AppStore.formatTimestamp(d.data()['createdAt'])}\n'
                                  'سەردان: ${d.data()['visitCount'] ?? 0} · هەڵدەگیرێت تا ${AppStore.formatDay(d.data()['retainUntil'])}',
                                ),
                                isThreeLine: true,
                                trailing: caseStatusChip((d.data()['status'] ?? CaseStatus.newCase).toString()),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  // ---------------- فایلە کەسییەکان (لەگەڵ ئەوانەی نەخۆش لای خۆی لایبردوون)
                  LiveQuery(
                    create: () => FirebaseService.streamFilesOf(p.uid),
                    builder: (context, snap) {
                      if (snap.hasError) return Center(child: Text('هەڵە: ${snap.error}'));
                      if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
                      final docs = [...snap.data!.docs]..sort(_byCreatedDesc);
                      if (docs.isEmpty) return const Center(child: Text('هیچ فایلێک نییە', style: TextStyle(color: Colors.grey)));
                      return ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final d in docs)
                            Builder(builder: (context) {
                              final f = d.data();
                              final image = f['image'];
                              final Uint8List? bytes = image is Blob ? image.bytes : null;
                              final note = (f['note'] ?? '').toString();
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(AppStore.formatTimestamp(f['createdAt']), style: const TextStyle(color: Colors.grey)),
                                      if (f['hiddenByPatient'] == true)
                                        const Text('نەخۆش لە لیستی خۆی لایبردووە', style: TextStyle(color: Colors.orange, fontSize: 12)),
                                      const SizedBox(height: 6),
                                      Text(note.isEmpty ? '📷' : note),
                                      if (bytes != null) ...[
                                        const SizedBox(height: 8),
                                        GestureDetector(
                                          onTap: () => showDialog(
                                            context: context,
                                            builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(bytes))),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.memory(bytes, height: 160, width: double.infinity, fit: BoxFit.cover),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
