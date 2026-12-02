import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/api_service.dart';
import '../widgets/common_widgets.dart';
import 'follow_up_page.dart';

class EmployeeDetailPage extends StatefulWidget {
  const EmployeeDetailPage({
    super.key,
    required this.employee,
    required this.apiClient,
    required this.onDataChanged,
  });

  final Employee employee;
  final HrisApiClient apiClient;
  final VoidCallback onDataChanged;

  @override
  State<EmployeeDetailPage> createState() => _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends State<EmployeeDetailPage> {
  late Employee _employee;
  bool _recalculating = false;

  @override
  void initState() {
    super.initState();
    _employee = widget.employee;
  }

  Future<void> _recalculate() async {
    setState(() => _recalculating = true);
    try {
      final updated =
          await widget.apiClient.recalculatePrediction(_employee.id);
      if (!mounted) return;
      setState(() => _employee = updated);
      widget.onDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prediksi Random Forest berhasil diperbarui.'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Karyawan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    child: Text(
                      _employee.initials,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _employee.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _employee.id,
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  InfoRow('Departemen', _employee.dept),
                  InfoRow('Jabatan', _employee.position),
                  InfoRow('Masa Kerja', _employee.tenure),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Estimasi Risiko Turnover'),
          RiskResult(employee: _employee),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _recalculating ? null : _recalculate,
            icon: const Icon(Icons.auto_graph),
            label: Text(
              _recalculating
                  ? 'Menghitung ulang...'
                  : 'Hitung Ulang (Random Forest)',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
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
              }
            },
            icon: const Icon(Icons.assignment_add),
            label: const Text('Buat Tindak Lanjut'),
          ),
        ],
      ),
    );
  }
}
