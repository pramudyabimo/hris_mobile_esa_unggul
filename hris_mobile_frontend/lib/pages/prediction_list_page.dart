import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../models/master_data.dart';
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
    this.onOpenSimulator,
  });

  final HrisApiClient apiClient;
  final HrisFirestoreService firestoreService;
  final int refreshToken;
  final VoidCallback onDataChanged;
  final VoidCallback? onOpenSimulator;

  @override
  State<PredictionListPage> createState() => _PredictionListPageState();
}

class _PredictionListPageState extends State<PredictionListPage> {
  static const List<String> _filters = ['Semua', 'Tinggi', 'Sedang', 'Rendah'];

  late Future<List<Employee>> _future;
  late Future<ModelInfo> _modelInfoFuture;
  String _selectedFilter = 'Semua';

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getPredictions();
    _modelInfoFuture = widget.apiClient.getModelInfo();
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
      _modelInfoFuture = widget.apiClient.getModelInfo();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prediksi Turnover'),
        actions: [
          if (widget.onOpenSimulator != null)
            IconButton(
              onPressed: widget.onOpenSimulator,
              icon: const Icon(Icons.science_outlined),
              tooltip: 'Simulasi Random Forest',
            ),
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
                FutureBuilder<ModelInfo>(
                  future: _modelInfoFuture,
                  builder: (context, infoSnap) {
                    final info = infoSnap.data;
                    if (info == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Model Random Forest Aktif',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navy,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  StatusBadge(
                                    label:
                                        'Akurasi ${info.accuracy.toStringAsFixed(1)}%',
                                    color: AppColors.green,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${info.nEstimators} pohon • max_depth ${info.maxDepth} • F1 ${info.f1Score.toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...info.featureImportances.map((fi) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 112,
                                        child: Text(
                                          fi.feature,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          child: LinearProgressIndicator(
                                            value: (fi.importance / 100)
                                                .clamp(0.0, 1.0),
                                            minHeight: 6,
                                            backgroundColor:
                                                AppColors.background,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 38,
                                        child: Text(
                                          '${fi.importance.toStringAsFixed(0)}%',
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.navy,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              if (widget.onOpenSimulator != null) ...[
                                const SizedBox(height: 6),
                                OutlinedButton.icon(
                                  onPressed: widget.onOpenSimulator,
                                  icon: const Icon(
                                    Icons.science_outlined,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Buka Simulasi Skenario Random Forest',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final f = _filters[index];
                      final selected = _selectedFilter == f;
                      return ChoiceChip(
                        label: Text(
                          f,
                          style: TextStyle(
                            color:
                                selected ? Colors.white : AppColors.textPrimary,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppColors.navy,
                        checkmarkColor: Colors.white,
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
