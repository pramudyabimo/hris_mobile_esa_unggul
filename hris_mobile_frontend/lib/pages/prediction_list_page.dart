import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'employee_detail_page.dart';

class PredictionListPage extends StatefulWidget {
  const PredictionListPage({
    super.key,
    required this.apiClient,
    required this.firestoreService,
    required this.refreshToken,
    required this.onDataChanged,
  });

  final HrisApiClient apiClient;
  final HrisFirestoreService firestoreService;
  final int refreshToken;
  final VoidCallback onDataChanged;

  @override
  State<PredictionListPage> createState() => _PredictionListPageState();
}

class _PredictionListPageState extends State<PredictionListPage> {
  static const List<String> _filters = ['Semua', 'Tinggi', 'Sedang', 'Rendah'];

  late Future<List<Employee>> _future;
  String _selectedFilter = 'Semua';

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
            icon: const Icon(Icons.refresh_rounded),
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
            return ErrorStateView(
              message: 'Gagal memuat prediksi:\n${snapshot.error}',
              onRetry: _reload,
            );
          }

          final allItems = snapshot.data ?? const [];
          final highCount =
              allItems.where((e) => e.riskLabel == 'Tinggi').length;
          final medCount =
              allItems.where((e) => e.riskLabel == 'Sedang').length;
          final lowCount =
              allItems.where((e) => e.riskLabel == 'Rendah').length;

          final filtered = _selectedFilter == 'Semua'
              ? allItems
              : allItems.where((e) => e.riskLabel == _selectedFilter).toList();

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        _MiniStat(
                          label: 'Tinggi',
                          value: '$highCount',
                          color: AppColors.red,
                        ),
                        const SizedBox(width: 12),
                        _MiniStat(
                          label: 'Sedang',
                          value: '$medCount',
                          color: AppColors.amberDark,
                        ),
                        const SizedBox(width: 12),
                        _MiniStat(
                          label: 'Rendah',
                          value: '$lowCount',
                          color: AppColors.green,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final f = _filters[index];
                      return ChoiceChip(
                        label: Text(f),
                        selected: _selectedFilter == f,
                        onSelected: (_) => setState(() => _selectedFilter = f),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: EmptyStateView(
                      icon: Icons.analytics_outlined,
                      title: 'Tidak ada data pada kategori ini',
                      subtitle: 'Pilih filter kategori risiko lainnya.',
                    ),
                  )
                else
                  ...filtered.map((employee) {
                    final barColor = AppColors.forRiskLabel(employee.riskLabel);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EmployeeDetailPage(
                                employee: employee,
                                apiClient: widget.apiClient,
                                firestoreService: widget.firestoreService,
                                onDataChanged: () {
                                  widget.onDataChanged();
                                  _reload();
                                },
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            employee.name,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${employee.id} • ${employee.dept} • ${employee.position}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    RiskBadge(
                                      label: employee.riskLabel,
                                      scoreText: employee.risk,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: (employee.riskScore / 100)
                                        .clamp(0.0, 1.0),
                                    minHeight: 6,
                                    backgroundColor: AppColors.background,
                                    color: barColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'Skor dihitung oleh model Random Forest pada backend sebagai bahan pertimbangan dan tetap memerlukan tinjauan oleh staf atau manajer HR.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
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

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
