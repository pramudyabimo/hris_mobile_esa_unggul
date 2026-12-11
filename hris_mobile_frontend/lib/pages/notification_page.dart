import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({
    super.key,
    required this.apiClient,
    required this.firestoreService,
    required this.notificationService,
    required this.onDataChanged,
  });

  final HrisApiClient apiClient;
  final HrisFirestoreService firestoreService;
  final HrisNotificationService notificationService;
  final VoidCallback onDataChanged;

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  late Future<List<NotificationItem>> _future;
  bool _sendingTest = false;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getNotifications();
  }

  void _reload() {
    setState(() {
      _future = widget.apiClient.getNotifications();
    });
  }

  Future<void> _sendTestNotification() async {
    setState(() => _sendingTest = true);
    try {
      const title = 'Pengingat Retensi HRIS';
      const body =
          'Periksa daftar karyawan risiko tinggi dan jadwal tindak lanjut hari ini.';
      await widget.apiClient.sendNotification(
        title: title,
        body: body,
        category: 'high_risk',
      );
      await widget.notificationService.showLocalNotification(
        title: title,
        body: body,
      );
      widget.onDataChanged();
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notifikasi uji terkirim dan tercatat ke Firebase.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim notifikasi uji: $e')),
      );
    } finally {
      if (mounted) setState(() => _sendingTest = false);
    }
  }

  Future<void> _markRead(NotificationItem item) async {
    if (item.isRead || item.id == 0) return;
    try {
      await widget.apiClient.markNotificationRead(item.id);
      widget.onDataChanged();
      _reload();
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    try {
      await widget.apiClient.markAllNotificationsRead();
      widget.onDataChanged();
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Semua notifikasi ditandai sudah dibaca.'),
        ),
      );
    } catch (_) {}
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'high_risk':
        return Icons.warning_amber_rounded;
      case 'follow_up':
        return Icons.assignment_turned_in_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _colorForCategory(String category) {
    switch (category) {
      case 'high_risk':
        return AppColors.red;
      case 'follow_up':
        return AppColors.blue;
      default:
        return AppColors.navy;
    }
  }

  Widget _buildList(List<NotificationItem> items, String sourceLabel) {
    if (items.isEmpty) {
      return EmptyStateView(
        icon: Icons.notifications_none_rounded,
        title: 'Belum ada notifikasi',
        subtitle:
            'Peringatan risiko turnover tinggi dan jadwal tindak lanjut akan muncul di sini.',
        action: SizedBox(
          width: 220,
          child: OutlinedButton.icon(
            onPressed: _sendingTest ? null : _sendTestNotification,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Kirim Notifikasi Uji'),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Row(
            children: [
              StatusBadge(label: 'Sumber: $sourceLabel', color: AppColors.blue),
              const Spacer(),
              Text(
                '${items.length} notifikasi',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          );
        }

        final item = items[index - 1];
        final color = _colorForCategory(item.category);
        return Card(
          color: item.isRead
              ? AppColors.surface
              : AppColors.blue.withValues(alpha: 0.04),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _markRead(item),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_iconForCategory(item.category),
                        color: color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                style: TextStyle(
                                  fontWeight: item.isRead
                                      ? FontWeight.w600
                                      : FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (!item.isRead)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.blue,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.body,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                        if (item.employeeCode != null &&
                            item.employeeCode!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'ID Karyawan: ${item.employeeCode}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final useFirestore = widget.firestoreService.isAvailable;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pusat Notifikasi'),
        actions: [
          IconButton(
            onPressed: _markAllRead,
            icon: const Icon(Icons.done_all_rounded),
            tooltip: 'Tandai semua dibaca',
          ),
          IconButton(
            onPressed: _sendingTest ? null : _sendTestNotification,
            icon: _sendingTest
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.notifications_active_outlined),
            tooltip: 'Kirim Notifikasi Uji (FCM)',
          ),
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: useFirestore
          ? StreamBuilder<List<NotificationItem>>(
              stream: widget.firestoreService.watchNotifications(),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                  return _buildList(snapshot.data!, 'Cloud Firestore Real-time');
                }
                return FutureBuilder<List<NotificationItem>>(
                  future: _future,
                  builder: (context, apiSnap) {
                    if (apiSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (apiSnap.hasError) {
                      return ErrorStateView(
                        message: 'Gagal memuat notifikasi:\n${apiSnap.error}',
                        onRetry: _reload,
                      );
                    }
                    return _buildList(
                      apiSnap.data ?? const [],
                      'PostgreSQL API',
                    );
                  },
                );
              },
            )
          : FutureBuilder<List<NotificationItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorStateView(
                    message: 'Gagal memuat notifikasi:\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                return _buildList(
                  snapshot.data ?? const [],
                  'PostgreSQL API',
                );
              },
            ),
    );
  }
}
