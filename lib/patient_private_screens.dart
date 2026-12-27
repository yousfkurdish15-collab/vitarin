import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'case_detail_screen.dart';
import 'tr.dart';

const Color _teal = Color(0xFF2C7A7B);

// داواکردنی پاسۆردی ئەکاونت (هەمان پاسۆردی چوونەژوورەوە) پێش کردنەوەی بەشێکی تایبەت
Future<bool> askAccountPassword(BuildContext context) async {
  final controller = TextEditingController();
  bool checking = false;
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        Future<void> check() async {
          if (controller.text.isEmpty) return;
          setDialogState(() {
            checking = true;
            error = null;
          });
          final result = await FirebaseService.reauthenticate(controller.text);
          if (!dialogContext.mounted) return;
          if (result == null) {
            Navigator.pop(dialogContext, true);
          } else {
            setDialogState(() {
              checking = false;
              error = AppLocalization.get(result);
            });
          }
        }

        return AlertDialog(
          title: Text(AppLocalization.get('password_request_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('ئەم بەشە تایبەتە. پاسۆردی ئەکاونتەکەت بنووسە.'), style: const TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: AppLocalization.get('password_label'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: const Icon(Icons.lock_outline, color: _teal),
                ),
                onSubmitted: (_) => checking ? null : check(),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: checking ? null : () => Navigator.pop(dialogContext, false),
              child: Text(AppLocalization.get('cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: checking ? null : check,
              child: checking
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(tr('کردنەوە'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    ),
  );
  return ok == true;
}

// ================================================================ ئەنجامی فەحسەکانم (پاسۆردی لەسەرە)
class PatientLabResultsScreen extends StatefulWidget {
  final UserAccount account;
  const PatientLabResultsScreen({super.key, required this.account});

  @override
  State<PatientLabResultsScreen> createState() => _PatientLabResultsScreenState();
}

class _PatientLabResultsScreenState extends State<PatientLabResultsScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamCasesOfPatient(widget.account.uid);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('ئەنجامی فەحسەکانم')), centerTitle: true),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text(AppLocalization.get('generic_error')));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final docs = snapshot.data!.docs
              .where((d) => d.data()['type'] == 'lab' && d.data()['labStatus'] == LabStatus.released && d.data()['hiddenByPatient'] != true)
              .toList()
            ..sort((a, b) {
              final ta = a.data()['updatedAt'] ?? a.data()['createdAt'];
              final tb = b.data()['updatedAt'] ?? b.data()['createdAt'];
              if (ta is! Timestamp) return 1;
              if (tb is! Timestamp) return -1;
              return tb.compareTo(ta);
            });
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('هێشتا هیچ ئەنجامێکی فەحس بۆت نەنێردراوە.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final d in docs)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.biotech, color: _teal),
                    title: Text(((d.data()['labTests'] as List?) ?? const []).join('، '), style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(AppStore.formatTimestamp(d.data()['updatedAt'] ?? d.data()['createdAt'])),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.patient, unlocked: true)),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ================================================================ فایلە چالاکەکان (چاودێری درێژخایەن)
// تەنها ئەو فایلانەی بەڕێوەبەر ڕەزامەندی داوە کراوە بمێننەوە. قوفڵن تا بەڕێوەبەر ڕێگە بدات نەخۆش بیانبینێت.
class ActiveCareFilesSection extends StatefulWidget {
  final UserAccount account;
  const ActiveCareFilesSection({super.key, required this.account});

  @override
  State<ActiveCareFilesSection> createState() => _ActiveCareFilesSectionState();
}

class _ActiveCareFilesSectionState extends State<ActiveCareFilesSection> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseService.streamCasesOfPatient(widget.account.uid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final docs = (snapshot.data?.docs ?? const []).where((d) => d.data()['activeCare'] == true && d.data()['status'] != CaseStatus.closed).toList();
        if (docs.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('فایلی چاودێری چالاک'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _teal)),
              const SizedBox(height: 6),
              for (final d in docs)
                Card(
                  color: const Color(0xFFE6FFFA),
                  child: ListTile(
                    leading: Icon(d.data()['patientCanView'] == true ? Icons.lock_open : Icons.lock, color: _teal),
                    title: Text((d.data()['service'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(d.data()['patientCanView'] == true
                        ? tr('بەڕێوەبەر ڕێگەی داوە ببینیت')
                        : tr('ئەم فایلە قوفڵە تا بەڕێوەبەر ڕێگە دەدات')),
                    onTap: () {
                      if (d.data()['patientCanView'] != true) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('ئەم فایلە قوفڵە تا بەڕێوەبەر ڕێگە دەدات'))));
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.patient, unlocked: true)),
                      );
                    },
                  ),
                ),
              const Divider(height: 24),
            ],
          ),
        );
      },
    );
  }
}

// کارتی کردنەوەی بەشێکی تایبەت لە پرۆفایل
class PrivateSectionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Future<void> Function() onOpen;
  const PrivateSectionTile({super.key, required this.icon, required this.title, required this.subtitle, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: _teal.withValues(alpha: 0.12), child: Icon(icon, color: _teal)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.lock_outline, color: Colors.grey),
        onTap: onOpen,
      ),
    );
  }
}
