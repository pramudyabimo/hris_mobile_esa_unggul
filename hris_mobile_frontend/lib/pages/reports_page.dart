import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({
    super.key,
    required this.apiClient,
    required this.refreshToken,
  });

  final HrisApiClient apiClient;
  final int refreshToken;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late Future<ReportSummary> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getReportSummary();
  }

  @override
  void didUpdateWidget(covariant ReportsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _reload();
    }
  }

  void _reload() {
    setState(() {
      _future = widget.apiClient.getReportSummary();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan HRIS'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: FutureBuilder<ReportSummary>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Gagal memuat laporan:\n${snapshot.error}',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _reload,
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            );
          }

          final report = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Ringkasan dan pemantauan dari database',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.people, color: AppColors.blue),
                  title: const Text('Ringkasan karyawan'),
                  subtitle: Text('${report.totalEmployees} karyawan terdata'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.analytics, color: AppColors.orange),
                  title: const Text('Distribusi risiko'),
                  subtitle: Text(
                    'Rendah: ${report.lowRiskCount} • Sedang: ${report.mediumRiskCount} • Tinggi: ${report.highRiskCount}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.assignment, color: AppColors.green),
                  title: const Text('Tindak lanjut retensi'),
                  subtitle: Text(
                    '${report.totalFollowUps} tercatat (${report.pendingFollowUps} belum selesai)',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                report.firestoreSyncEnabled
                    ? 'Status database: PostgreSQL + Cloud Firestore paralel aktif.'
                    : 'Status database: PostgreSQL aktif (sinkronisasi Cloud Firestore siap diaktifkan via .env).',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          );
        },
      ),
    );
  }
}
