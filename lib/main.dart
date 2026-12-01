import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'src/app.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('Background message received: ${message.messageId}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  const screenshotMode = bool.fromEnvironment('APP_STORE_SCREENSHOTS');
  if (!screenshotMode) {
    await _initNotifications();
  }

  runApp(const MindaptixCrmApp());
}

Future<void> _initNotifications() async {
  final messaging = FirebaseMessaging.instance;

  // 1. Request notification permissions (required for iOS and Android 13+)
  try {
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    debugPrint(
      'Notification permission status: ${settings.authorizationStatus}',
    );
  } catch (e) {
    debugPrint('Error requesting notification permissions: $e');
  }

  // 2. Initialize the FCM device token without writing the credential to logs.
  try {
    // ignore: deprecated_member_use
    final token = await messaging.getToken();
    debugPrint(
      token == null ? 'FCM token unavailable.' : 'FCM token acquired.',
    );

    // Listen for token refreshes
    // ignore: deprecated_member_use
    messaging.onTokenRefresh.listen((_) {
      debugPrint('FCM token refreshed.');
    });
  } catch (e) {
    debugPrint('Error retrieving FCM token: $e');
  }

  // 3. Listen to incoming foreground messages and show visual in-app banner
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    final title =
        message.notification?.title ??
        message.data['title'] ??
        'New Notification';
    final body =
        message.notification?.body ??
        message.data['body'] ??
        message.data['message'] ??
        '';

    debugPrint('FCM onMessage received: $title | $body');

    // Show floating in-app banner immediately
    appScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        padding: const EdgeInsets.all(14),
        backgroundColor: const Color(0xFF262626),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 5),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF6D28D9).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.notifications_active_rounded,
                color: Color(0xFF6D28D9),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  });

  // 4. Handle notification clicks (background & terminated states)
  FirebaseMessaging.instance.getInitialMessage().then((message) {
    if (message != null) {
      debugPrint(
        'App opened from terminated state via notification: ${message.messageId}',
      );
    }
  });

  FirebaseMessaging.onMessageOpenedApp.listen((message) {
    debugPrint(
      'App opened from background via notification: ${message.messageId}',
    );
  });
}
