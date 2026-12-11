import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.apiClient,
    required this.authService,
    required this.session,
    required this.refreshToken,
    required this.onSessionUpdated,
    this.onOpenEmployees,
    this.onOpenPredictions,
    this.onOpenFollowUps,
    this.onOpenNotifications,
    this.onOpenProfile,
    this.onOpenSimulator,
    this.onOpenAdmin,
  });

  final HrisApiClient apiClient;
  final HrisAuthService authService;
  final UserSession session;
  final int refreshToken;
  final ValueChanged<UserSession> onSessionUpdated;
  final VoidCallback? onOpenEmployees;
  final VoidCallback? onOpenPredictions;
  final VoidCallback? onOpenFollowUps;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenSimulator;
  final VoidCallback? onOpenAdmin;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<DashboardSummary> _future;
  bool _sendingVerify = false;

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

  Future<void> _resendVerification() async {
    setState(() => _sendingVerify = true);
    try {
      await widget.authService.resendVerificationEmail();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Email verifikasi dikirim ulang ke ${widget.session.email}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _sendingVerify = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DashboardSummary>(
      future: _future,
      builder: (context, snapshot) {
        final unread = snapshot.data?.unreadNotifications ?? 0;

        return Scaffold(
          appBar: AppBar(
            title: const Text('HRIS Mobile'),
            actions: [
              IconButton(
                onPressed: widget.onOpenNotifications,
                tooltip: 'Notifikasi',
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
              IconButton(
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Muat ulang',
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12, left: 4),
                child: InkWell(
                  onTap: widget.onOpenProfile,
                  borderRadius: BorderRadius.circular(20),
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    child: Text(
                      widget.session.initials,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: _buildBody(snapshot),
        );
      },
    );
  }

  Widget _buildBody(AsyncSnapshot<DashboardSummary> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return ErrorStateView(
        message: 'Gagal memuat dashboard:\n${snapshot.error}',
        onRetry: _reload,
      );
    }

    final summary = snapshot.data!;
    final dist = summary.distribution;

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, ${widget.session.fullName}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Peran: ${widget.session.role} • Ringkasan kepegawaian',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!widget.session.emailVerified) ...[
            const SizedBox(height: 14),
            Card(
              color: AppColors.orange.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.mark_email_unread_outlined,
                      color: AppColors.amberDark,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Email belum diverifikasi. Periksa kotak masuk Anda untuk mengaktifkan notifikasi akun penuh.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _sendingVerify ? null : _resendVerification,
                      child: Text(_sendingVerify ? '...' : 'Kirim'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: MetricCard(
                  label: 'Total Karyawan',
                  value: '${summary.totalEmployees}',
                  icon: Icons.people_outline_rounded,
                  color: AppColors.blue,
                  onTap: widget.onOpenEmployees,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MetricCard(
                  label: 'Risiko Tinggi',
                  value: '${summary.highRiskCount}',
                  icon: Icons.warning_amber_rounded,
                  color: AppColors.red,
                  onTap: widget.onOpenPredictions,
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
                  color: AppColors.amberDark,
                  onTap: widget.onOpenFollowUps,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MetricCard(
                  label: 'Risiko Rendah',
                  value: '${summary.lowRiskCount}',
                  icon: Icons.check_circle_outline_rounded,
                  color: AppColors.green,
                  onTap: widget.onOpenPredictions,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const SectionTitle('Distribusi Risiko Turnover'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(
                children: [
                  RiskBar(
                    label: 'Risiko Rendah',
                    count: dist.lowCount,
                    percent: dist.lowPercent,
                    color: AppColors.green,
                  ),
                  RiskBar(
                    label: 'Risiko Sedang',
                    count: dist.mediumCount,
                    percent: dist.mediumPercent,
                    color: AppColors.orange,
                  ),
                  RiskBar(
                    label: 'Risiko Tinggi',
                    count: dist.highCount,
                    percent: dist.highPercent,
                    color: AppColors.red,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const SectionTitle('Perlu Ditinjau'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.assignment_turned_in_outlined,
                      color: AppColors.amberDark,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    '${summary.followUpCount} tindak lanjut tercatat',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Kelola status dan lihat output real-time Firestore',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenFollowUps,
                ),
                const Divider(),
                ListTile(
                  leading: Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: AppColors.blue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.analytics_outlined,
                      color: AppColors.blue,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Tinjau prediksi karyawan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Lihat peringkat estimasi risiko Random Forest',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenPredictions,
                ),
                const Divider(),
                ListTile(
                  leading: Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.science_outlined,
                      color: AppColors.navy,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Simulasi skenario Random Forest',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Uji perubahan lembur, kepuasan & promosi secara interaktif',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenSimulator,
                ),
                if (widget.onOpenAdmin != null) ...[
                  const Divider(),
                  ListTile(
                    leading: Container(
                      height: 38,
                      width: 38,
                      decoration: BoxDecoration(
                        color: AppColors.green.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: AppColors.green,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Modul Admin (Data Master & ML)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Kelola departemen, jabatan, pengguna & threshold model',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: widget.onOpenAdmin,
                  ),
                ],
                const Divider(),
                ListTile(
                  leading: Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: AppColors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.red,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Pusat notifikasi & uji FCM',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    summary.unreadNotifications > 0
                        ? '${summary.unreadNotifications} notifikasi belum dibaca'
                        : 'Semua notifikasi telah dibaca',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenNotifications,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
