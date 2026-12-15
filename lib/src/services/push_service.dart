import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'mindaptix_v1_api.dart';

/// Links this phone's Firebase token to the signed-in CRM user, so the server can push
/// task deadline reminders, approvals and announcements even when the app is closed.
class PushService {
  PushService._();

  static StreamSubscription<String>? _refreshSub;
  static String? _token;

  static String get _platform => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    _ => kIsWeb ? 'web' : 'other',
  };

  static Future<void> register(MindaptixV1ApiClient client) async {
    if (const bool.fromEnvironment('APP_STORE_SCREENSHOTS')) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      _token = await messaging.getToken();
      if (_token != null) await client.registerDevice(_token!, _platform);
      await _refreshSub?.cancel();
      _refreshSub = messaging.onTokenRefresh.listen((token) {
        _token = token;
        client.registerDevice(token, _platform);
      });
    } catch (error) {
      debugPrint('Push registration skipped: $error');
    }
  }

  /// Call before logging out, while the session is still valid.
  static Future<void> unregister(MindaptixV1ApiClient client) async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    final token = _token;
    _token = null;
    if (token != null) await client.unregisterDevice(token);
  }
}
