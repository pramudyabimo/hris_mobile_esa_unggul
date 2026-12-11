import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({
    super.key,
    required this.apiClient,
    required this.firestoreService,
    required this.refreshToken,
    this.onOpenFollowUps,
  });

  final HrisApiClient apiClient;
  final HrisFirestoreService firestoreService;
  final int refreshToken;
  final VoidCallback? onOpenFollowUps;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late Future<ReportSummary> _future;
  int _selectedCollection = 0; // 0: Prediksi, 1: Tindak Lanjut, 2: Notifikasi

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

  Widget _buildFirestoreOutputSection() {
    if (!widget.firestoreService.isAvailable) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.cloud_queue_rounded, color: AppColors.textMuted),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Output real-time Cloud Firestore akan tampil otomatis setelah google-services.json terpasang di perangkat Android.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_selectedCollection == 0) {
      return StreamBuilder<List<FirestorePredictionRecord>>(
        stream: widget.firestoreService.watchPredictions(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Belum ada dokumen di koleksi turnover_predictions Cloud Firestore.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            );
          }
          return Column(
            children: items.take(8).map((rec) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      '${rec.name} (${rec.employeeCode})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      'Dept: ${rec.dept} • ${rec.factors.isNotEmpty ? rec.factors.first : "Tersinkronisasi"}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    trailing: RiskBadge(
                      label: rec.riskLabel,
                      scoreText: '${rec.riskScore.round()}%',
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      );
    }

    if (_selectedCollection == 1) {
      return StreamBuilder<List<FollowUpItem>>(
        stream: widget.firestoreService.watchFollowUps(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Belum ada dokumen di koleksi retention_follow_ups Cloud Firestore.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            );
          }
          return Column(
            children: items.take(8).map((fu) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      '${fu.actionType} — ${fu.employeeName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${fu.responsible} • ${fu.followUpDate}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    trailing: StatusBadge(
                      label: fu.status,
                      color: AppColors.forFollowUpStatus(fu.status),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      );
    }

    return StreamBuilder<List<NotificationItem>>(
      stream: widget.firestoreService.watchNotifications(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Belum ada dokumen di koleksi notifications Cloud Firestore.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          );
        }
        return Column(
          children: items.take(8).map((n) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.notifications_outlined,
                    color: AppColors.blue,
                  ),
                  title: Text(
                    n.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    n.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan HRIS'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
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
            return ErrorStateView(
              message: 'Gagal memuat laporan:\n${snapshot.error}',
              onRetry: _reload,
            );
          }

          final report = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                const SectionTitle('Ringkasan Database Utama'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.people_outline_rounded,
                          color: AppColors.blue,
                        ),
                        title: const Text(
                          'Ringkasan karyawan',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${report.totalEmployees} karyawan terdata'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(
                          Icons.analytics_outlined,
                          color: AppColors.amberDark,
                        ),
                        title: const Text(
                          'Distribusi risiko Random Forest',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'Rendah: ${report.lowRiskCount} • Sedang: ${report.mediumRiskCount} • Tinggi: ${report.highRiskCount}',
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(
                          Icons.assignment_turned_in_outlined,
                          color: AppColors.green,
                        ),
                        title: const Text(
                          'Tindak lanjut retensi',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${report.totalFollowUps} total (${report.pendingFollowUps} aktif, ${report.completedFollowUps} selesai)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: widget.onOpenFollowUps,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  color: report.firestoreSyncEnabled
                      ? AppColors.green.withValues(alpha: 0.06)
                      : AppColors.surface,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          report.firestoreSyncEnabled
                              ? Icons.cloud_done_outlined
                              : Icons.storage_outlined,
                          color: report.firestoreSyncEnabled
                              ? AppColors.green
                              : AppColors.navy,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            report.firestoreSyncEnabled
                                ? 'Database paralel aktif: PostgreSQL + Cloud Firestore tersinkronisasi.'
                                : 'Database utama PostgreSQL aktif. Aktifkan ENABLE_FIRESTORE_SYNC=true di .env untuk sinkronisasi paralel Cloud Firestore.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SectionTitle(
                  'Output Data Cloud Firestore',
                  trailing: StatusBadge(
                    label: widget.firestoreService.isAvailable
                        ? 'Real-time'
                        : 'Siap',
                    color: widget.firestoreService.isAvailable
                        ? AppColors.green
                        : AppColors.textMuted,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(
                        'Prediksi Turnover',
                        style: TextStyle(
                          color: _selectedCollection == 0
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: _selectedCollection == 0
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _selectedCollection == 0,
                      selectedColor: AppColors.navy,
                      checkmarkColor: Colors.white,
                      onSelected: (_) =>
                          setState(() => _selectedCollection = 0),
                    ),
                    ChoiceChip(
                      label: Text(
                        'Tindak Lanjut',
                        style: TextStyle(
                          color: _selectedCollection == 1
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: _selectedCollection == 1
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _selectedCollection == 1,
                      selectedColor: AppColors.navy,
                      checkmarkColor: Colors.white,
                      onSelected: (_) =>
                          setState(() => _selectedCollection = 1),
                    ),
                    ChoiceChip(
                      label: Text(
                        'Log Notifikasi',
                        style: TextStyle(
                          color: _selectedCollection == 2
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: _selectedCollection == 2
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _selectedCollection == 2,
                      selectedColor: AppColors.navy,
                      checkmarkColor: Colors.white,
                      onSelected: (_) =>
                          setState(() => _selectedCollection = 2),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildFirestoreOutputSection(),
                const SizedBox(height: 14),
                const Text(
                  'Catatan: Skor estimasi turnover dihasilkan oleh model Random Forest dan tetap memerlukan peninjauan staf atau manajer HR.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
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
