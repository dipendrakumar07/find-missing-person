import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'config/secrets.dart';

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  /// Client Firebase key is required by the SDK. It is never rendered in the UI.
  /// Restrict this key in Google Cloud Console (Android/iOS app restriction).
  static const String _apiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: AppSecrets.firebaseApiKey,
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: _apiKey,
    appId: '1:693676677133:web:e470936494674e15805d44',
    messagingSenderId: '693676677133',
    projectId: 'findmissingperson-2267f',
    authDomain: 'findmissingperson-2267f.firebaseapp.com',
    storageBucket: 'findmissingperson-2267f.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: _apiKey,
    appId: '1:693676677133:android:e470936494674e15805d44',
    messagingSenderId: '693676677133',
    projectId: 'findmissingperson-2267f',
    storageBucket: 'findmissingperson-2267f.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: _apiKey,
    appId: '1:693676677133:ios:e470936494674e15805d44',
    messagingSenderId: '693676677133',
    projectId: 'findmissingperson-2267f',
    storageBucket: 'findmissingperson-2267f.firebasestorage.app',
    iosBundleId: 'com.example.findMissingPerson',
  );
}
