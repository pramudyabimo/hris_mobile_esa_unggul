import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    try {
      await Firebase.initializeApp();
    } catch (_) {}
  }
}

abstract class HrisNotificationService {
  String? get currentToken;

  Future<void> initializeForUser({
    required String email,
    String? uid,
  });

  Future<void> showLocalNotification({
    required String title,
    required String body,
  });
}

class FirebaseNotificationService implements HrisNotificationService {
  FirebaseNotificationService({
    required HrisApiClient apiClient,
  }) : _apiClient = apiClient;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'hris_alerts',
    'Notifikasi HRIS Mobile',
    description:
        'Peringatan risiko turnover tinggi, jadwal tindak lanjut retensi, dan pembaruan HRIS.',
    importance: Importance.high,
  );

  final HrisApiClient _apiClient;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  String? _token;

  @override
  String? get currentToken => _token;

  @override
  Future<void> initializeForUser({
    required String email,
    String? uid,
  }) async {
    if (Firebase.apps.isEmpty || kIsWeb) return;

    try {
      if (!_initialized) {
        const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
        const initSettings = InitializationSettings(android: androidInit);
        await _localNotifications.initialize(initSettings);

        await _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(_channel);

        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );

        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final notif = message.notification;
          if (notif != null) {
            showLocalNotification(
              title: notif.title ?? 'Notifikasi HRIS',
              body: notif.body ?? '',
            );
          }
        });
        _initialized = true;
      }

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        _token = token;
        try {
          await _apiClient.registerFcmToken(
            userEmail: email,
            fcmToken: token,
            platform: defaultTargetPlatform.name,
          );
        } catch (_) {}

        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(uid ?? email)
              .set({
            'fcm_token': token,
            'fcm_updated_at': DateTime.now().toUtc().toIso8601String(),
          }, SetOptions(merge: true));
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Inisialisasi FCM dilewati: $e');
    }
  }

  @override
  Future<void> showLocalNotification({
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    try {
      await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}
  }
}
