// notifications_screen.dart
// ئاگادارکردنەوەکانی ناو ئەپ (زەنگۆڵە + لیست).
// ⚠️ لەم وەشانەدا تەنها ناو ئەپە: کاتێک ئەپەکە کراوەیە یەکسەر دەردەکەوێت.
// push notification (کاتێک ئەپ داخراوە) لە کاتی بڵاوکردنەوە بە FCM + Cloud Functions زیاد دەکرێت.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'manager_delete.dart';
import 'main.dart';
import 'app_store.dart';
import 'case_detail_screen.dart';
import 'live_query.dart';
import 'tr.dart';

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

class NotificationsScreen extends StatefulWidget {
  final NotificationStreamFactory create;
  final CaseViewer viewer;
  final UserAccount? staffAccount;

  const NotificationsScreen({super.key, required this.create, required this.viewer, this.staffAccount});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'all';
  NotificationStreamFactory get create => widget.create;
  CaseViewer get viewer => widget.viewer;
  UserAccount? get staffAccount => widget.staffAccount;

  // دوگمەکانی پاڵاوتن: هەموو / پەسەندکراو / ڕەتکراوە
  Widget _pills() => Container(
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), boxShadow: const [BoxShadow(color: Color(0x1417507A), blurRadius: 12, offset: Offset(0, 4))]),
        child: Row(
          children: [
            for (final e in {'all': tr('هەموو'), 'ok': tr('پەسەندکراو'), 'no': tr('ڕەتکراوە')}.entries)
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _filter = e.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: _filter == e.key ? VC.teal : Colors.transparent,
                      borderRadius: BorderRadius.circular(26),
                      gradient: _filter == e.key ? const LinearGradient(colors: [Color(0xFF0E7C86), Color(0xFF17A59B)]) : null,
                    ),
                    child: Text(e.value, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: _filter == e.key ? Colors.white : VC.ink)),
                  ),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VC.bg,
      appBar: VAppBar(
        title: Text(AppLocalization.get('notifications_title')),
        centerTitle: true,
      ),
      body: LiveQuery(
        create: create,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${AppLocalization.get('generic_error')}\n${snap.error}', textAlign: TextAlign.center));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: VC.teal));
          final all = _sorted(snap.data!);
          final docs = all.where((d) {
            if (_filter == 'all') return true;
            final k = _kind('${AppLocalization.get((d.data()['title'] ?? '').toString())} ${d.data()['body'] ?? ''}');
            return _filter == 'ok' ? k.color == VC.green && k.type != Icons.forum : k.color == VC.red;
          }).toList();
          final list = _list(docs);
          return Column(children: [_pills(), Expanded(child: list)]);
        },
      ),
    );
  }

  Widget _list(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 170,
                    height: 130,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(width: 150, height: 100, margin: const EdgeInsets.only(top: 30), decoration: BoxDecoration(color: const Color(0xFFE3F0FA), borderRadius: BorderRadius.circular(60))),
                        Positioned(left: 8, bottom: 14, child: Transform.rotate(angle: -0.5, child: sIcon(Icons.eco, VC.green, 40))),
                        Positioned(right: 8, bottom: 14, child: Transform.rotate(angle: 0.5, child: sIcon(Icons.eco, VC.green, 40))),
                        Positioned(bottom: 6, child: sIcon(Icons.mail, const Color(0xFF5B9BE0), 84)),
                        Positioned(top: 8, child: sIcon(Icons.notifications, const Color(0xFFF5A623), 50)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(AppLocalization.get('no_notifications'), style: const TextStyle(color: VC.ink, fontWeight: FontWeight.w700, fontSize: 15)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i];
              final n = d.data();
              final read = n['read'] == true;
              final caseId = (n['caseId'] ?? '').toString();
              final title = AppLocalization.get((n['title'] ?? '').toString());
              final k = _kind('$title ${n['body'] ?? ''}');
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(k.color.withValues(alpha: 0.10), Colors.white),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: k.color.withValues(alpha: 0.35)),
                  boxShadow: const [BoxShadow(color: Color(0x1217507A), blurRadius: 12, offset: Offset(0, 5))],
                ),
                child: ListTile(
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  leading: sIcon(k.type, k.typeColor, 34),
                  // ناونیشان دەکرێت کلیلی وەرگێڕان بێت (بۆ ئاگادارکردنەوەی نەخۆش بە زمانی خۆی)
                  title: Text(title, style: TextStyle(fontWeight: read ? FontWeight.w700 : FontWeight.w900, color: VC.ink, fontSize: 15)),
                  subtitle: Text('${n['body'] ?? ''}\n${AppStore.formatTimestamp(n['createdAt'])}', style: const TextStyle(color: VC.slate, height: 1.4)),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ManagerDeleteButton(ref: d.reference, what: 'ئاگادارکردنەوە', label: (n['title'] ?? '').toString(), log: false, edit: false),
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(color: k.color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: k.color.withValues(alpha: 0.4), blurRadius: 6, offset: const Offset(0, 2))]),
                        child: Icon(k.icon, color: Colors.white, size: 19),
                      ),
                    ],
                  ),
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
  }
}

// ڕەنگ و ئایکۆنی ئاگادارکردنەوە بەپێی ناوەڕۆکەکەی (سەوز = باش، سوور = مەترسی، نارنجی = چاوەڕوان، شین = زانیاری)
({Color color, Color soft, IconData icon, IconData type, Color typeColor}) _kind(String t) {
  bool has(List<String> w) => w.any(t.contains);
  if (has(['🚨', 'فریاکەوتن', 'ڕەت', 'هەڵوەشا', 'بلۆک', 'سڕا', 'رفض', 'إلغاء', 'طوارئ', 'reject', 'cancel', 'emergenc'])) {
    return (color: VC.red, soft: VC.redSoft, icon: Icons.close, type: Icons.event_busy, typeColor: VC.navy);
  }
  if (has(['قبوڵ', 'پەسەند', 'ئامادە', 'تەواو', '✓', '✅', 'قبول', 'جاهز', 'accept', 'approv', 'ready'])) {
    return (color: VC.green, soft: VC.greenSoft, icon: Icons.check, type: Icons.event_available, typeColor: VC.navy);
  }
  if (has(['چاوەڕێ', 'دواکەوت', 'بیرخستنەوە', 'کات', 'انتظار', 'تأخ', 'wait', 'late', 'remind'])) {
    return (color: VC.orange, soft: VC.orangeSoft, icon: Icons.schedule, type: Icons.calendar_month, typeColor: VC.navy);
  }
  if (has(['نامە', 'چات', 'رسالة', 'message', 'chat'])) {
    return (color: VC.green, soft: VC.greenSoft, icon: Icons.chat_bubble, type: Icons.forum, typeColor: const Color(0xFF25A244));
  }
  return (color: VC.blue, soft: VC.blueSoft, icon: Icons.priority_high, type: Icons.campaign, typeColor: VC.blue);
}
