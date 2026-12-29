// staff_pending_screen.dart
// ستافی نوێ دوای تۆمارکردن لە ژوورەوە دەمێنێتەوە و چاوەڕێی بەڕێوەبەر دەکات.
// کاتێک بەڕێوەبەر پەسەندی کرد، یەکسەر ئاگادار دەکرێتەوە و دەچێتە ناو بەشی ستاف.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'firebase_service.dart';
import 'app_store.dart';
import 'main.dart';
import 'staff_dashboard_screen.dart';
import 'tr.dart';

const Color _teal = Color(0xFF2C7A7B);

class StaffPendingScreen extends StatefulWidget {
  final String uid;
  final String name;
  const StaffPendingScreen({super.key, required this.uid, this.name = ''});
  @override
  State<StaffPendingScreen> createState() => _StaffPendingScreenState();
}

class _StaffPendingScreenState extends State<StaffPendingScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _me = FirebaseService.users.doc(widget.uid).snapshots();
  bool _moved = false;

  Future<void> _logout() async {
    await FirebaseService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeScreen()), (_) => false);
  }

  void _approved(UserAccount a) {
    if (_moved) return;
    _moved = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.verified, color: Colors.green, size: 56),
          title: Text(tr('ئەکاونتەکەت پەسەند کرا ✅')),
          content: Text(tr('بەڕێوەبەر ئەکاونتەکەتی پەسەند کرد. ئێستا دەتوانیت کار بکەیت.'), textAlign: TextAlign.center),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              onPressed: () => Navigator.pop(c),
              child: Text(tr('دەستپێکردن'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => StaffDashboardScreen(account: a)), (_) => false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: Text(tr('چاوەڕوانی پەسەندکردن')),
        actions: [IconButton(icon: const Icon(Icons.logout), tooltip: tr('چوونەدەرەوە'), onPressed: _logout)],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _me,
        builder: (context, snap) {
          final d = snap.data;
          final data = d?.data();
          if (d != null && data != null && data['status'] == 'approved') {
            _approved(UserAccount.fromMap(d.id, data));
          }
          // ڕەتکرایەوە (ئەکاونتەکە سڕایەوە)
          final rejected = d != null && d.exists == false || snap.hasError;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(rejected ? Icons.cancel : Icons.hourglass_top, size: 80, color: rejected ? Colors.red : Colors.orange),
                const SizedBox(height: 20),
                Text(
                  rejected ? tr('داواکارییەکەت پەسەند نەکرا') : tr('داواکارییەکەت نێردرا ✓'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  rejected
                      ? tr('بۆ زانیاری زیاتر پەیوەندی بە بەڕێوەبەرەوە بکە.')
                      : tr('چاوەڕێی پەسەندکردنی بەڕێوەبەر بکە. کاتێک پەسەند کرا، لێرە یەکسەر ئاگادار دەکرێیتەوە و دەچیتە ناو بەشی ستاف. پێویست ناکات دووبارە بچیتە ژوورەوە.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Colors.black54, height: 1.6),
                ),
                if (!rejected) ...[
                  const SizedBox(height: 28),
                  const SizedBox(width: 160, child: LinearProgressIndicator(color: _teal, backgroundColor: Color(0xFFE2F0EF))),
                ],
                const SizedBox(height: 30),
                OutlinedButton.icon(onPressed: _logout, icon: const Icon(Icons.logout), label: Text(tr('چوونەدەرەوە'))),
              ]),
            ),
          );
        },
      ),
    );
  }
}
