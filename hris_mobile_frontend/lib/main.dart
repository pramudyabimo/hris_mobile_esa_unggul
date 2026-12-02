import 'package:flutter/material.dart';

import 'pages/login_page.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';

void main() => runApp(HRISApp());

class HRISApp extends StatelessWidget {
  HRISApp({
    super.key,
    HrisApiClient? apiClient,
  }) : apiClient = apiClient ?? HttpHrisApiClient();

  final HrisApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HRIS Mobile',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: LoginPage(apiClient: apiClient),
    );
  }
}
