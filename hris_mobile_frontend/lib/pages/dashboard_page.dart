import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.apiClient,
    required this.session,
    required this.refreshToken,
    this.onOpenPredictions,
  });

  final HrisApiClient apiClient;
  final UserSession session;
  final int refreshToken;
  final VoidCallback? onOpenPredictions;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<DashboardSummary> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getDashboard();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _reload();
    }
  }

  void _reload() {
    setState(() {
      _future = widget.apiClient.getDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HRIS Mobile'),
        backgroundColor: AppColors.background,
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: FutureBuilder<DashboardSummary>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Gagal memuat dashboard:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final summary = snapshot.data!;
          final dist = summary.distribution;

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Halo, ${widget.session.fullName} 👋',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  'Peran: ${widget.session.role} • Ringkasan data kepegawaian',
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: MetricCard(
                        label: 'Karyawan',
                        value: '${summary.totalEmployees}',
                        icon: Icons.people,
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricCard(
                        label: 'Risiko Tinggi',
                        value: '${summary.highRiskCount}',
                        icon: Icons.warning_amber,
                        color: AppColors.red,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: MetricCard(
                        label: 'Tindak Lanjut',
                        value: '${summary.followUpCount}',
                        icon: Icons.assignment_outlined,
                        color: AppColors.orange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricCard(
                        label: 'Risiko Rendah',
                        value: '${summary.lowRiskCount}',
                        icon: Icons.check_circle_outline,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const SectionTitle('Distribusi Risiko Turnover'),
                RiskBar(
                  label: 'Rendah',
                  percent: dist.lowPercent,
                  color: AppColors.green,
                ),
                RiskBar(
                  label: 'Sedang',
                  percent: dist.mediumPercent,
                  color: AppColors.orange,
                ),
                RiskBar(
                  label: 'Tinggi',
                  percent: dist.highPercent,
                  color: AppColors.red,
                ),
                const SizedBox(height: 22),
                const SectionTitle('Perlu Ditinjau'),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.orange,
                    ),
                    title: Text(
                      '${summary.followUpCount} tindak lanjut tercatat',
                    ),
                    subtitle: const Text('Periksa status dan penanggung jawab'),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.person_search,
                      color: AppColors.blue,
                    ),
                    title: const Text('Tinjau prediksi karyawan'),
                    subtitle: const Text('Lihat daftar estimasi risiko turnover'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: widget.onOpenPredictions,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
