import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Registers FCM token and handles background/foreground messages.
///
/// Actual delivery to another locked phone requires the Cloud Function in
/// `/functions` (triggered when a notification doc is created).
class PushMessagingService {
  PushMessagingService._();

  static final PushMessagingService instance = PushMessagingService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  bool _started = false;

  /// Call once after Firebase.initializeApp (e.g. from main).
  static Future<void> setupBackgroundHandler() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  Future<void> startForUser(String uid) async {
    if (uid.isEmpty || kIsWeb) {
      return;
    }
    try {
      final NotificationSettings settings =
          await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      final String? token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveToken(uid, token);
      }

      if (!_started) {
        _started = true;
        _messaging.onTokenRefresh.listen((String t) {
          if (uid.isNotEmpty) {
            _saveToken(uid, t);
          }
        });
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          // Foreground: system tray may not show; in-app bell still updates.
          debugPrint(
            'FCM foreground: ${message.notification?.title} '
            '${message.notification?.body}',
          );
        });
      }
    } catch (e) {
      debugPrint('PushMessagingService.startForUser: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set(
        <String, dynamic>{
          'fcmToken': token,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}
