// File generated with Firebase configuration options for mindaptixcrm.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDMbj0zhAFCTZnMf9fWkw7jpUPlmgAnozY',
    appId: '1:790779407008:android:8921e7be8fb7a73d5637c5',
    messagingSenderId: '790779407008',
    projectId: 'mindaptixcrm',
    storageBucket: 'mindaptixcrm.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDQWFAH9x8A307oECylWjMkeVzHBTNQxA8',
    appId: '1:790779407008:ios:5248fbf660275af85637c5',
    messagingSenderId: '790779407008',
    projectId: 'mindaptixcrm',
    storageBucket: 'mindaptixcrm.firebasestorage.app',
    iosBundleId: 'com.example.mindaptixCrmApp',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyDQWFAH9x8A307oECylWjMkeVzHBTNQxA8',
    appId: '1:790779407008:ios:5248fbf660275af85637c5',
    messagingSenderId: '790779407008',
    projectId: 'mindaptixcrm',
    storageBucket: 'mindaptixcrm.firebasestorage.app',
    iosBundleId: 'com.example.mindaptixCrmApp',
  );
}
