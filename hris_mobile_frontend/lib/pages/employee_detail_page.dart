import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../models/employee.dart';
import '../models/master_data.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'employee_form_page.dart';
import 'follow_up_page.dart';
import 'prediction_simulator_page.dart';

class EmployeeDetailPage extends StatefulWidget {
  const EmployeeDetailPage({
    super.key,
    required this.employee,
    required this.apiClient,
    required this.firestoreService,
    required this.onDataChanged,
  });

  final Employee employee;
  final HrisApiClient apiClient;
  final HrisFirestoreService firestoreService;
  final VoidCallback onDataChanged;

  @override
  State<EmployeeDetailPage> createState() => _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends State<EmployeeDetailPage> {
  late Employee _employee;
  late Future<List<FollowUpItem>> _followUpsFuture;
  late Future<List<PredictionHistoryItem>> _historyFuture;
  bool _recalculating = false;

  @override
  void initState() {
    super.initState();
    _employee = widget.employee;
    _followUpsFuture =
        widget.apiClient.getFollowUps(employeeCode: _employee.id);
    _historyFuture = widget.apiClient.getPredictionHistory(_employee.id);
  }

  void _reloadFollowUps() {
    setState(() {
      _followUpsFuture =
          widget.apiClient.getFollowUps(employeeCode: _employee.id);
    });
  }

  void _reloadHistory() {
    setState(() {
      _historyFuture = widget.apiClient.getPredictionHistory(_employee.id);
    });
  }

  Future<void> _recalculate() async {
    setState(() => _recalculating = true);
    try {
      final updated =
          await widget.apiClient.recalculatePrediction(_employee.id);
      if (!mounted) return;
      setState(() => _employee = updated);
      _reloadHistory();
      widget.onDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Prediksi Random Forest diperbarui dan disinkronkan ke Firestore.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memperbarui prediksi: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _recalculating = false);
      }
    }
  }

  Future<void> _editEmployee() async {
    final updated = await Navigator.push<Employee>(
      context,
      MaterialPageRoute(
        builder: (_) => EmployeeFormPage(
          apiClient: widget.apiClient,
          existingEmployee: _employee,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _employee = updated);
      _reloadHistory();
      widget.onDataChanged();
    }
  }

  Future<void> _deleteEmployee() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Data Karyawan'),
        content: Text(
          'Hapus ${_employee.name} (${_employee.id}) beserta seluruh riwayat prediksi dan tindak lanjutnya?',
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
      await widget.apiClient.deleteEmployee(_employee.id);
      widget.onDataChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_employee.name} berhasil dihapus.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus karyawan: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Karyawan'),
        actions: [
          IconButton(
            onPressed: _editEmployee,
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Ubah karyawan',
          ),
          IconButton(
            onPressed: _deleteEmployee,
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
            tooltip: 'Hapus karyawan',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    child: Text(
                      _employee.initials,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _employee.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _employee.id,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  InfoRow('Departemen', _employee.dept),
                  const Divider(),
                  InfoRow('Jabatan', _employee.position),
                  const Divider(),
                  InfoRow('Masa Kerja', _employee.tenure),
                  const Divider(),
                  InfoRow('Jam Lembur', '${_employee.overtimeHours} jam/bulan'),
                  const Divider(),
                  InfoRow(
                    'Kepuasan Kerja',
                    '${_employee.satisfactionScore.toStringAsFixed(1)} / 5.0',
                  ),
                  const Divider(),
                  InfoRow(
                    'Promosi 2 Tahun',
                    _employee.promotionLast2Yrs ? 'Pernah promosi' : 'Belum ada',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Estimasi Risiko Turnover'),
          RiskResult(employee: _employee),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _recalculating ? null : _recalculate,
                  icon: const Icon(Icons.auto_graph_rounded, size: 18),
                  label: Text(
                    _recalculating ? 'Menghitung...' : 'Hitung Ulang',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    final saved = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FollowUpPage(
                          employee: _employee,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    );
                    if (saved == true) {
                      widget.onDataChanged();
                      _reloadFollowUps();
                    }
                  },
                  icon: const Icon(Icons.assignment_add, size: 18),
                  label: const Text('Buat Tindak Lanjut'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PredictionSimulatorPage(
                    apiClient: widget.apiClient,
                    initialEmployee: _employee,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.science_outlined, size: 18),
            label: const Text('Simulasi Ubah Skenario (What-If)'),
          ),
          const SizedBox(height: 22),
          const SectionTitle('Riwayat Prediksi Random Forest'),
          FutureBuilder<List<PredictionHistoryItem>>(
            future: _historyFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final history = snapshot.data ?? const [];
              if (history.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Belum ada riwayat prediksi tersimpan.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                );
              }
              return Card(
                child: Column(
                  children: history.take(5).map((h) {
                    final isLast = h == history.take(5).last;
                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          title: Text(
                            'Skor ${h.riskScore.toStringAsFixed(1)}% (${h.riskLabel})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            h.factors.isNotEmpty
                                ? h.factors.first
                                : h.predictedAt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: RiskBadge(label: h.riskLabel),
                        ),
                        if (!isLast) const Divider(),
                      ],
                    );
                  }).toList(),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          const SectionTitle('Riwayat Tindak Lanjut'),
          FutureBuilder<List<FollowUpItem>>(
            future: _followUpsFuture,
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
                      'Belum ada tindak lanjut retensi untuk karyawan ini.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                );
              }
              return Column(
                children: items
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              item.actionType,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${item.responsible} • ${item.followUpDate}${item.notes.isNotEmpty ? '\n${item.notes}' : ''}',
                            ),
                            trailing: StatusBadge(
                              label: item.status,
                              color: AppColors.forFollowUpStatus(item.status),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
