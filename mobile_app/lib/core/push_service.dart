import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Optional Firebase Cloud Messaging (FCM) push notification service.
/// Gracefully skips initialization if `google-services.json` is not yet configured.
class PushService {
  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static bool _notificationsReady = false;
  static bool _initialized = false;

  static Future<void> _ensureLocalNotificationsReady() async {
    if (_notificationsReady || kIsWeb || !Platform.isAndroid) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(settings);

    final androidImpl = _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl != null) {
      await androidImpl.createNotificationChannel(
        const AndroidNotificationChannel(
          'iaso_med_alerts',
          'Health & Visit Alerts',
          description: 'Appointment updates, messages, and report alerts',
          importance: Importance.high,
        ),
      );
      await androidImpl.createNotificationChannel(
        const AndroidNotificationChannel(
          'iaso_med_updates',
          'App Updates',
          description: 'Live APK download progress and speed for IASO Med updates',
          importance: Importance.low,
        ),
      );
    }
    _notificationsReady = true;
  }

  static Future<void> init() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    try {
      await Firebase.initializeApp();
      await _ensureLocalNotificationsReady();

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();

      // Show foreground FCM notifications in the Android notification bar
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        final notif = message.notification;
        if (notif == null || !_notificationsReady) return;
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
