import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class FollowUpListPage extends StatefulWidget {
  const FollowUpListPage({
    super.key,
    required this.apiClient,
    required this.firestoreService,
    required this.onDataChanged,
  });

  final HrisApiClient apiClient;
  final HrisFirestoreService firestoreService;
  final VoidCallback onDataChanged;

  @override
  State<FollowUpListPage> createState() => _FollowUpListPageState();
}

class _FollowUpListPageState extends State<FollowUpListPage> {
  static const List<String> _statuses = ['Terjadwal', 'Proses', 'Selesai'];
  static const List<String> _filters = ['Semua', 'Terjadwal', 'Proses', 'Selesai'];

  late Future<List<FollowUpItem>> _future;
  String _selectedStatus = 'Semua';

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getFollowUps();
  }

  void _reload() {
    setState(() {
      _future = widget.apiClient.getFollowUps();
    });
  }

  Future<void> _changeStatus(FollowUpItem item, String newStatus) async {
    if (item.status == newStatus) return;
    try {
      await widget.apiClient.updateFollowUpStatus(
        followUpId: item.id,
        status: newStatus,
      );
      widget.onDataChanged();
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status tindak lanjut ${item.employeeName} diperbarui ke $newStatus.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memperbarui status: $e')),
      );
    }
  }

  Future<void> _deleteItem(FollowUpItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Tindak Lanjut'),
        content: Text(
          'Hapus catatan "${item.actionType}" untuk ${item.employeeName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await widget.apiClient.deleteFollowUp(item.id);
      widget.onDataChanged();
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tindak lanjut berhasil dihapus.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus tindak lanjut: $e')),
      );
    }
  }

  Widget _buildContent(List<FollowUpItem> items, String sourceLabel) {
    final filtered = _selectedStatus == 'Semua'
        ? items
        : items.where((i) => i.status == _selectedStatus).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final f = _filters[idx];
                final selected = _selectedStatus == f;
                return ChoiceChip(
                  label: Text(
                    f,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.textPrimary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppColors.navy,
                  checkmarkColor: Colors.white,
                  onSelected: (_) => setState(() => _selectedStatus = f),
                );
              },
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateView(
                  icon: Icons.assignment_outlined,
                  title: 'Belum ada tindak lanjut retensi',
                  subtitle:
                      'Buka detail karyawan untuk membuat rencana tindak lanjut baru atau ubah filter status.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Row(
                        children: [
                          StatusBadge(
                            label: 'Sumber: $sourceLabel',
                            color: AppColors.green,
                          ),
                          const Spacer(),
                          Text(
                            '${filtered.length} catatan',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      );
                    }

                    final item = filtered[index - 1];
                    final statusColor = AppColors.forFollowUpStatus(item.status);
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.actionType,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                ),
                                StatusBadge(
                                  label: item.status,
                                  color: statusColor,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${item.employeeName} (${item.employeeCode})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Penanggung jawab: ${item.responsible} • ${item.followUpDate}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            if (item.notes.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                item.notes,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            const Divider(),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: _statuses.map((st) {
                                      final selected = item.status == st;
                                      return ChoiceChip(
                                        label: Text(
                                          st,
                                          style: TextStyle(
                                            color: selected
                                                ? Colors.white
                                                : AppColors.textPrimary,
                                            fontWeight: selected
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        selected: selected,
                                        selectedColor: AppColors.navy,
                                        checkmarkColor: Colors.white,
                                        onSelected: (_) =>
                                            _changeStatus(item, st),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _deleteItem(item),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.red,
                                  ),
                                  tooltip: 'Hapus',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final useFirestore = widget.firestoreService.isAvailable;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Tindak Lanjut'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: useFirestore
          ? StreamBuilder<List<FollowUpItem>>(
              stream: widget.firestoreService.watchFollowUps(),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                  return _buildContent(
                    snapshot.data!,
                    'Cloud Firestore Real-time',
                  );
                }
                return FutureBuilder<List<FollowUpItem>>(
                  future: _future,
                  builder: (context, apiSnap) {
                    if (apiSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (apiSnap.hasError) {
                      return ErrorStateView(
                        message: 'Gagal memuat tindak lanjut:\n${apiSnap.error}',
                        onRetry: _reload,
                      );
                    }
                    return _buildContent(
                      apiSnap.data ?? const [],
                      'PostgreSQL API',
                    );
                  },
                );
              },
            )
          : FutureBuilder<List<FollowUpItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorStateView(
                    message: 'Gagal memuat tindak lanjut:\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                return _buildContent(
                  snapshot.data ?? const [],
                  'PostgreSQL API',
                );
              },
            ),
    );
  }
}
