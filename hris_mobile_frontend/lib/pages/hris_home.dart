import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import 'dashboard_page.dart';
import 'employee_list_page.dart';
import 'prediction_list_page.dart';
import 'reports_page.dart';

class HRISHome extends StatefulWidget {
  const HRISHome({
    super.key,
    required this.apiClient,
    required this.session,
  });

  final HrisApiClient apiClient;
  final UserSession session;

  @override
  State<HRISHome> createState() => _HRISHomeState();
}

class _HRISHomeState extends State<HRISHome> {
  int _selectedIndex = 0;
  int _refreshToken = 0;

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  void _notifyDataChanged() {
    setState(() => _refreshToken++);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(
        apiClient: widget.apiClient,
        session: widget.session,
        refreshToken: _refreshToken,
        onOpenPredictions: () => _selectTab(2),
      ),
      EmployeeListPage(
        apiClient: widget.apiClient,
        onDataChanged: _notifyDataChanged,
      ),
      PredictionListPage(
        apiClient: widget.apiClient,
        refreshToken: _refreshToken,
        onDataChanged: _notifyDataChanged,
      ),
      ReportsPage(
        apiClient: widget.apiClient,
        refreshToken: _refreshToken,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Karyawan',
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics),
            label: 'Prediksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Laporan',
          ),
        ],
      ),
    );
  }
}
