import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'pages/login_page.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase belum terinisialisasi (mode fallback aktif): $e');
  }
  runApp(HRISApp());
}

class HRISApp extends StatelessWidget {
  HRISApp({
    super.key,
    HrisApiClient? apiClient,
    HrisAuthService? authService,
    HrisNotificationService? notificationService,
    HrisFirestoreService? firestoreService,
  })  : apiClient = apiClient ?? HttpHrisApiClient(),
        authService = authService ??
            FirebaseHrisAuthService(
              apiClient: apiClient ?? HttpHrisApiClient(),
            ),
        notificationService = notificationService ??
            FirebaseNotificationService(
              apiClient: apiClient ?? HttpHrisApiClient(),
            ),
        firestoreService = firestoreService ?? CloudFirestoreService();

  final HrisApiClient apiClient;
  final HrisAuthService authService;
  final HrisNotificationService notificationService;
  final HrisFirestoreService firestoreService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HRIS Mobile',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: LoginPage(
        apiClient: apiClient,
        authService: authService,
        notificationService: notificationService,
        firestoreService: firestoreService,
      ),
    );
  }
}
