// push_service.dart
// ئاگاداری لە دەرەوەی ئەپ (Push) تەنها بۆ بەڕێوەبەر.
// ئەپەکە «تۆکن»ی مۆبایل/وێبگەڕەکەی بەڕێوەبەر لە fcmTokens/{uid} پاشەکەوت دەکات؛
// Cloud Function (functions/index.js) لە کاتی هەر ئاگادارییەکی نوێی بەڕێوەبەر، Push دەنێرێت.
// تا Blaze و کلیلی VAPID (وێب) / ئەپی ئەندرۆید لە Firebase دانەنرابن، هیچ ناکات.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'push_web_stub.dart' if (dart.library.js_interop) 'push_web.dart' as web;

class PushService {
  static bool _done = false;

  static Future<void> registerManager() async {
    if (_done) return;
    _done = true;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      String? token;
      String platform;
      if (kIsWeb) {
        if (DefaultFirebaseOptions.vapidKey.isEmpty) return;
        token = await web.webPushToken(DefaultFirebaseOptions.vapidKey);
        platform = 'web';
      } else {
        if (!DefaultFirebaseOptions.androidReady) return;
        final m = FirebaseMessaging.instance;
        final s = await m.requestPermission();
        if (s.authorizationStatus == AuthorizationStatus.denied) return;
        token = await m.getToken();
        platform = 'android';
      }
      if (token == null || token.isEmpty) return;
      await FirebaseFirestore.instance.collection('fcmTokens').doc(uid).set({
        'tokens': FieldValue.arrayUnion([token]),
        'platforms': FieldValue.arrayUnion([platform]),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('push: $e');
    }
  }
}
