import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Konfigurasi FirebaseOptions untuk project `hris-mobile-2759a`.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Firebase pada HRIS Mobile didukung untuk Android dan Web (Chrome). '
          'Jalankan di Emulator/HP Android atau Chrome (flutter run -d chrome).',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDw8d1YwR3XU_isuwHr5Xtt_qgKwu_F_FA',
    appId: '1:586933438418:android:35402d69ec33105d1aaa0b',
    messagingSenderId: '586933438418',
    projectId: 'hris-mobile-2759a',
    storageBucket: 'hris-mobile-2759a.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDw8d1YwR3XU_isuwHr5Xtt_qgKwu_F_FA',
    appId: '1:586933438418:android:35402d69ec33105d1aaa0b',
    messagingSenderId: '586933438418',
    projectId: 'hris-mobile-2759a',
    authDomain: 'hris-mobile-2759a.firebaseapp.com',
    storageBucket: 'hris-mobile-2759a.firebasestorage.app',
  );
}
