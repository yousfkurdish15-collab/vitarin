import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'case_detail_screen.dart';
import 'tr.dart';
import 'lab_screens.dart';
import 'package:image_picker/image_picker.dart';
import 'file_screen.dart';

const Color _teal = Color(0xFF2C7A7B);

// داواکردنی پاسۆردی ئەکاونت (هەمان پاسۆردی چوونەژوورەوە) پێش کردنەوەی بەشێکی تایبەت
// پاسۆرد یەکجار دەپرسرێت و ١٠ خولەک کراوە دەمێنێت (بڕیاری خاوەن 2026-12-28)
DateTime? _unlockedUntil;
const int unlockMinutes = 10;

Future<bool> askAccountPassword(BuildContext context) async {
  if (_unlockedUntil != null && DateTime.now().isBefore(_unlockedUntil!)) return true;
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
  if (ok == true) _unlockedUntil = DateTime.now().add(const Duration(minutes: unlockMinutes));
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
          final pending = snapshot.data!.docs
              .where((d) => d.data()['type'] == 'lab' && d.data()['labStatus'] != LabStatus.released && d.data()['status'] != 'cancelled')
              .toList();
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
          if (docs.isEmpty && pending.isEmpty) {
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
              if (pending.isNotEmpty) ...[
                Text(tr('⏳ چاوەڕوانی ئەنجام'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                for (final d in pending)
                  Card(
                    color: const Color(0xFFFFF8E1),
                    child: ListTile(
                      leading: const Icon(Icons.hourglass_top, color: Colors.orange),
                      title: Text(((d.data()['labTests'] as List?) ?? const []).join('، ')),
                      subtitle: Text('${d.data()['patientName'] ?? ''} · ${AppStore.formatTimestamp(d.data()['createdAt'])}'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: d.id, viewer: CaseViewer.patient)),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                if (docs.isNotEmpty) Text(tr('✅ ئەنجامە ئامادەکان'), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
              ],
              // خشتەی بەراورد بۆ هەر کەسێک (خۆی یان ئەندامی خێزان)
              for (final name in {for (final d in docs) (d.data()['patientName'] ?? '').toString()})
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if ({for (final d in docs) d.data()['patientName']}.length > 1)
                    Padding(padding: const EdgeInsets.only(top: 6), child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold))),
                  LabTrendTable(caseIds: [for (final d in docs) if ((d.data()['patientName'] ?? '').toString() == name) d.id]),
                ]),
              for (final d in docs)
                Card(
                  child: ListTile(
                    leading: Icon(d.data()['labAbnormal'] == true ? Icons.warning_amber : Icons.biotech, color: d.data()['labAbnormal'] == true ? Colors.red : _teal),
                    title: Text(((d.data()['labTests'] as List?) ?? const []).join('، '),
                        style: TextStyle(fontWeight: FontWeight.bold, color: d.data()['labAbnormal'] == true ? Colors.red : null)),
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

// ================================================================ وێنەی پڕۆفایل (ئارەزوومەندانە، بۆ هەمووان)
class ProfilePhotoEditor extends StatefulWidget {
  final UserAccount account;
  final double radius;
  const ProfilePhotoEditor({super.key, required this.account, this.radius = 55});

  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor> {
  bool _busy = false;

  Future<void> _change() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.camera_alt), title: Text(tr('کامێرا')), onTap: () => Navigator.pop(sheetContext, 'camera')),
            ListTile(leading: const Icon(Icons.photo_library), title: Text(tr('گەلەری')), onTap: () => Navigator.pop(sheetContext, 'gallery')),
            if (widget.account.photo != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: Text(tr('لابردنی وێنە'), style: const TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(sheetContext, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      if (choice == 'remove') {
        await FirebaseService.users.doc(widget.account.uid).update({'photo': FieldValue.delete()});
        widget.account.photo = null;
      } else {
        final x = await ImagePicker().pickImage(
          source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 60,
          maxWidth: 400,
          maxHeight: 400,
        );
        if (x != null) {
          final bytes = await x.readAsBytes();
          if (bytes.length > 250 * 1024) {
            messenger.showSnackBar(SnackBar(content: Text(AppLocalization.get('image_too_big'))));
          } else {
            await FirebaseService.users.doc(widget.account.uid).update({'photo': Blob(bytes)});
            widget.account.photo = bytes;
          }
        }
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.account.photo;
    return Center(
      child: Stack(
        children: [
          CircleAvatar(
            radius: widget.radius,
            backgroundColor: _teal.withValues(alpha: 0.1),
            backgroundImage: photo != null ? MemoryImage(photo) : null,
            child: photo == null ? Icon(Icons.person, size: widget.radius * 1.15, color: _teal) : null,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: InkWell(
              onTap: _busy ? null : _change,
              child: CircleAvatar(
                radius: 17,
                backgroundColor: _teal,
                child: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.camera_alt, size: 18, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================ پڕۆفایلی ستاف (هەموو ڕۆڵەکان)
class StaffProfileScreen extends StatelessWidget {
  final UserAccount account;
  final String roleName;
  const StaffProfileScreen({super.key, required this.account, required this.roleName});

  Widget _info(IconData icon, String label, String value) => ListTile(
        leading: Icon(icon, color: _teal),
        title: Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        subtitle: Text(value.isEmpty ? '-' : value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('پڕۆفایلی من')), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ProfilePhotoEditor(account: account),
          const SizedBox(height: 12),
          Center(child: Text(account.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _teal))),
          Center(child: Text(roleName, style: const TextStyle(color: Colors.grey))),
          const SizedBox(height: 16),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                _info(Icons.badge_outlined, tr('ناو'), account.name),
                const Divider(height: 1),
                _info(Icons.cake_outlined, tr('تەمەن'), account.age),
                const Divider(height: 1),
                _info(Icons.phone_android, tr('ژمارەی مۆبایل'), account.phone),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrivateSectionTile(
            icon: Icons.biotech,
            title: tr('ئەنجامی فەحسەکانم'),
            subtitle: tr('ئەنجامی ئەو فەحسانەی لە ڤیتارین کراون'),
            onOpen: () async {
              final nav = Navigator.of(context);
              if (await askAccountPassword(context)) {
                nav.push(MaterialPageRoute(builder: (_) => PatientLabResultsScreen(account: account)));
              }
            },
          ),
          PrivateSectionTile(
            icon: Icons.receipt_long,
            title: tr('ڕەچەتە و فەحسەکانی خۆم'),
            subtitle: tr('وێنەی ڕەچەتەی پزیشک، ئەنجامی فەحسی دەرەوە و تێبینی'),
            onOpen: () async {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => FileScreen(account: account)));
            },
          ),
        ],
      ),
    );
  }
}
