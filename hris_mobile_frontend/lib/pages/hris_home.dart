import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import 'admin_module_page.dart';
import 'dashboard_page.dart';
import 'employee_list_page.dart';
import 'follow_up_list_page.dart';
import 'login_page.dart';
import 'notification_page.dart';
import 'prediction_list_page.dart';
import 'prediction_simulator_page.dart';
import 'profile_page.dart';
import 'reports_page.dart';

class HRISHome extends StatefulWidget {
  const HRISHome({
    super.key,
    required this.apiClient,
    required this.authService,
    required this.notificationService,
    required this.firestoreService,
    required this.session,
  });

  final HrisApiClient apiClient;
  final HrisAuthService authService;
  final HrisNotificationService notificationService;
  final HrisFirestoreService firestoreService;
  final UserSession session;

  @override
  State<HRISHome> createState() => _HRISHomeState();
}

class _HRISHomeState extends State<HRISHome> {
  int _selectedIndex = 0;
  int _refreshToken = 0;
  late UserSession _session;

  bool get _isAdmin => _session.role == 'Admin Sistem';

  @override
  void initState() {
    super.initState();
    _session = widget.session;
  }

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  void _notifyDataChanged() {
    setState(() => _refreshToken++);
  }

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationPage(
          apiClient: widget.apiClient,
          firestoreService: widget.firestoreService,
          notificationService: widget.notificationService,
          onDataChanged: _notifyDataChanged,
        ),
      ),
    );
  }

  void _openFollowUps() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FollowUpListPage(
          apiClient: widget.apiClient,
          firestoreService: widget.firestoreService,
          onDataChanged: _notifyDataChanged,
        ),
      ),
    );
  }

  void _openSimulator() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PredictionSimulatorPage(apiClient: widget.apiClient),
      ),
    );
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilePage(
          session: _session,
          authService: widget.authService,
          firestoreService: widget.firestoreService,
          notificationService: widget.notificationService,
          onSessionUpdated: (updated) => setState(() => _session = updated),
          onSignedOut: () {
            if (!mounted) return;
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => LoginPage(
                  apiClient: widget.apiClient,
                  authService: widget.authService,
                  notificationService: widget.notificationService,
                  firestoreService: widget.firestoreService,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardPage(
        apiClient: widget.apiClient,
        authService: widget.authService,
        session: _session,
        refreshToken: _refreshToken,
        onSessionUpdated: (updated) => setState(() => _session = updated),
        onOpenEmployees: () => _selectTab(1),
        onOpenPredictions: () => _selectTab(2),
        onOpenFollowUps: _openFollowUps,
        onOpenNotifications: _openNotifications,
        onOpenProfile: _openProfile,
        onOpenSimulator: _openSimulator,
        onOpenAdmin: _isAdmin ? () => _selectTab(4) : null,
      ),
      EmployeeListPage(
        apiClient: widget.apiClient,
        firestoreService: widget.firestoreService,
        refreshToken: _refreshToken,
        onDataChanged: _notifyDataChanged,
      ),
      PredictionListPage(
        apiClient: widget.apiClient,
        firestoreService: widget.firestoreService,
        refreshToken: _refreshToken,
        onDataChanged: _notifyDataChanged,
        onOpenSimulator: _openSimulator,
      ),
      ReportsPage(
        apiClient: widget.apiClient,
        firestoreService: widget.firestoreService,
        refreshToken: _refreshToken,
        onOpenFollowUps: _openFollowUps,
      ),
      if (_isAdmin)
        AdminModulePage(
          apiClient: widget.apiClient,
          refreshToken: _refreshToken,
          onDataChanged: _notifyDataChanged,
          onOpenFollowUps: _openFollowUps,
          onOpenNotifications: _openNotifications,
        ),
    ];

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Beranda',
      ),
      const NavigationDestination(
        icon: Icon(Icons.people_outline_rounded),
        selectedIcon: Icon(Icons.people_rounded),
        label: 'Karyawan',
      ),
      const NavigationDestination(
        icon: Icon(Icons.analytics_outlined),
        selectedIcon: Icon(Icons.analytics_rounded),
        label: 'Prediksi',
      ),
      const NavigationDestination(
        icon: Icon(Icons.bar_chart_outlined),
        selectedIcon: Icon(Icons.bar_chart_rounded),
        label: 'Laporan',
      ),
      if (_isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings_rounded),
          label: 'Admin',
        ),
    ];

    final safeIndex = _selectedIndex >= pages.length ? 0 : _selectedIndex;

    return Scaffold(
      body: IndexedStack(index: safeIndex, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: NavigationBar(
          selectedIndex: safeIndex,
          onDestinationSelected: _selectTab,
          destinations: destinations,
        ),
      ),
    );
  }
}
