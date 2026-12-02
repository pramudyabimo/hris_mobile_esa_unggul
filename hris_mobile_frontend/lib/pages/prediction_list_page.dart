import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'employee_detail_page.dart';

class PredictionListPage extends StatefulWidget {
  const PredictionListPage({
    super.key,
    required this.apiClient,
    required this.refreshToken,
    required this.onDataChanged,
  });

  final HrisApiClient apiClient;
  final int refreshToken;
  final VoidCallback onDataChanged;

  @override
  State<PredictionListPage> createState() => _PredictionListPageState();
}

class _PredictionListPageState extends State<PredictionListPage> {
  late Future<List<Employee>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getPredictions();
  }

  @override
  void didUpdateWidget(covariant PredictionListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _reload();
    }
  }

  void _reload() {
    setState(() {
      _future = widget.apiClient.getPredictions();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prediksi Turnover'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: FutureBuilder<List<Employee>>(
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
                  Text('Gagal memuat prediksi:\n${snapshot.error}',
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

          final items = snapshot.data ?? const [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Daftar estimasi risiko karyawan (Random Forest)',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 12),
              ...items.map((employee) {
                final color = AppColors.forRiskLabel(employee.riskLabel);
                return Card(
                  child: ListTile(
                    leading: Icon(Icons.analytics, color: color),
                    title: Text(employee.name),
                    subtitle: Text('${employee.id} • ${employee.dept}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          employee.risk,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        Text(
                          employee.riskLabel,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EmployeeDetailPage(
                          employee: employee,
                          apiClient: widget.apiClient,
                          onDataChanged: widget.onDataChanged,
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              const Text(
                'Skor dihitung oleh model Random Forest pada backend dan tetap memerlukan tinjauan HR.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          );
        },
      ),
    );
  }
}
