// notifications_screen.dart
// ئاگادارکردنەوەکانی ناو ئەپ (زەنگۆڵە + لیست).
// ⚠️ لەم وەشانەدا تەنها ناو ئەپە: کاتێک ئەپەکە کراوەیە یەکسەر دەردەکەوێت.
// push notification (کاتێک ئەپ داخراوە) لە کاتی بڵاوکردنەوە بە FCM + Cloud Functions زیاد دەکرێت.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'manager_delete.dart';
import 'main.dart';
import 'app_store.dart';
import 'case_detail_screen.dart';
import 'live_query.dart';

typedef NotificationStreamFactory = Stream<QuerySnapshot<Map<String, dynamic>>> Function();

List<QueryDocumentSnapshot<Map<String, dynamic>>> _sorted(QuerySnapshot<Map<String, dynamic>> snap) {
  final docs = [...snap.docs];
  docs.sort((a, b) {
    final ta = a.data()['createdAt'];
    final tb = b.data()['createdAt'];
    if (ta is! Timestamp) return -1;
    if (tb is! Timestamp) return 1;
    return tb.compareTo(ta);
  });
  return docs;
}

// زەنگۆڵەی AppBar لەگەڵ ژمارەی نەخوێندراوەکان
class NotificationBell extends StatelessWidget {
  final NotificationStreamFactory create;
  final CaseViewer viewer;
  final UserAccount? staffAccount;

  const NotificationBell({super.key, required this.create, required this.viewer, this.staffAccount});

  @override
  Widget build(BuildContext context) {
    return LiveQuery(
      create: create,
      builder: (context, snap) {
        final unread = snap.hasData ? snap.data!.docs.where((d) => d.data()['read'] != true).length : 0;
        return IconButton(
          tooltip: AppLocalization.get('notifications_title'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => NotificationsScreen(create: create, viewer: viewer, staffAccount: staffAccount)),
          ),
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            child: const Icon(Icons.notifications_outlined),
          ),
        );
      },
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  final NotificationStreamFactory create;
  final CaseViewer viewer;
  final UserAccount? staffAccount;

  const NotificationsScreen({super.key, required this.create, required this.viewer, this.staffAccount});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: Text(AppLocalization.get('notifications_title')),
        centerTitle: true,
      ),
      body: LiveQuery(
        create: create,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${AppLocalization.get('generic_error')}\n${snap.error}', textAlign: TextAlign.center));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFF2C7A7B)));
          final docs = _sorted(snap.data!);
          if (docs.isEmpty) {
            return Center(child: Text(AppLocalization.get('no_notifications'), style: const TextStyle(color: Colors.grey)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i];
              final n = d.data();
              final read = n['read'] == true;
              final caseId = (n['caseId'] ?? '').toString();
              return Card(
                color: read ? null : const Color(0xFFE6FFFA),
                child: ListTile(
                  leading: Icon(read ? Icons.notifications_none : Icons.notifications_active, color: const Color(0xFF2C7A7B)),
                  // ناونیشان دەکرێت کلیلی وەرگێڕان بێت (بۆ ئاگادارکردنەوەی نەخۆش بە زمانی خۆی)
                  title: Text(AppLocalization.get((n['title'] ?? '').toString()), style: TextStyle(fontWeight: read ? FontWeight.normal : FontWeight.bold)),
                  subtitle: Text('${n['body'] ?? ''}\n${AppStore.formatTimestamp(n['createdAt'])}'),
                  isThreeLine: true,
                  trailing: ManagerDeleteButton(ref: d.reference, what: 'ئاگادارکردنەوە', label: (n['title'] ?? '').toString(), log: false, edit: false),
                  onTap: () {
                    if (!read) d.reference.update({'read': true}).catchError((_) {});
                    if (caseId.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: caseId, viewer: viewer, staffAccount: staffAccount)),
                      );
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
