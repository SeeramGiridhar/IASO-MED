import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Optional Firebase Cloud Messaging (FCM) push notification service.
/// Gracefully skips initialization if `google-services.json` is not yet configured.
class PushService {
  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();

      // Show foreground FCM notifications in the Android notification bar
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        final notif = message.notification;
        if (notif == null) return;
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            'iaso_med_alerts',
            'Health & Visit Alerts',
            channelDescription: 'Appointment updates, messages, and report alerts',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );
        await _localNotifications.show(
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
          notif.title ?? 'IASO Med',
          notif.body ?? '',
          details,
        );
      });

      _initialized = true;
    } catch (_) {
      // Safe fallback when google-services.json is absent or in unit tests
    }
  }

  /// Returns the device FCM token if Firebase initialized successfully.
  static Future<String?> getToken() async {
    if (!_initialized) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }
}
