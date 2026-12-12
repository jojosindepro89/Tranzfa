import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  final options = PushNotificationService.firebaseOptions;
  if (options != null && Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: options);
  }
}

class PushNotificationService {
  PushNotificationService._();

  static final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static final List<Map<String, dynamic>> _received = [];
  static bool _initialized = false;
  static bool _authorized = false;
  static bool get isInitialized => _initialized;
  static bool get isAuthorized => _authorized;
  static Stream<Map<String, dynamic>> get messages => _controller.stream;
  static List<Map<String, dynamic>> get received => List.unmodifiable(_received);
  static FirebaseOptions? get firebaseOptions => _firebaseOptions();

  static FirebaseOptions? _firebaseOptions() {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    if (apiKey.isEmpty || appId.isEmpty || senderId.isEmpty || projectId.isEmpty) {
      return null;
    }

    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      iosBundleId: defaultTargetPlatform == TargetPlatform.iOS
          ? const String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID')
          : null,
    );
  }

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      final options = _firebaseOptions();
      if (options == null) return;
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      _authorized = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      _initialized = true;
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onMessage.listen((message) => _publish(message, showAlert: true));
      FirebaseMessaging.onMessageOpenedApp.listen(_publish);
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) _publish(initialMessage);
    } on FirebaseException {
      // Firebase platform configuration is optional during local development.
      _initialized = false;
    } catch (_) {
      _initialized = false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!_initialized) return false;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true, badge: true, sound: true,
      );
      _authorized = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      return _authorized;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> getToken() async {
    if (!_initialized || !_authorized) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  static Stream<String> get tokenRefreshes => FirebaseMessaging.instance.onTokenRefresh;

  static void _publish(RemoteMessage message, {bool showAlert = false}) {
    final title = message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) return;
    final item = <String, dynamic>{
      'id': message.data['notificationId']?.toString() ?? message.messageId ?? DateTime.now().microsecondsSinceEpoch.toString(),
      'title': title ?? 'Tranzfa notification',
      'body': body ?? '',
      'type': message.data['type']?.toString() ?? 'general',
      'receivedAt': DateTime.now(),
      'isRead': false,
    };
    _received.insert(0, item);
    if (_received.length > 100) _received.removeLast();
    _controller.add(item);
    if (showAlert) {
      messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(body == null || body.isEmpty ? (title ?? 'New notification') : '$title: $body')),
      );
    }
  }
}
