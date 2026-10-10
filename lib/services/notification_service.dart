import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class VitarinNotificationService {
  static final FlutterLocalNotificationsPlugin local = FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: ios);
    await local.initialize(settings: settings);
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true, provisional: false);
    if (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS) {
      await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    }
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    FirebaseMessaging.onMessage.listen(_showForeground);
  }

  static Future<void> _showForeground(RemoteMessage message) async {
    const details = AndroidNotificationDetails('vitarin_main', 'ڤیتارین', importance: Importance.max, priority: Priority.high);
    const ios = DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true);
    await local.show(
      id: message.hashCode & 0x7fffffff,
      title: message.notification?.title ?? 'ڤیتارین',
      body: message.notification?.body,
      notificationDetails: const NotificationDetails(android: details, iOS: ios),
    );
  }

  static Future<String?> token() => FirebaseMessaging.instance.getToken();
}
