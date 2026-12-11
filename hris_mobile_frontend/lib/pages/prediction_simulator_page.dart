import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../models/master_data.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class PredictionSimulatorPage extends StatefulWidget {
  const PredictionSimulatorPage({
    super.key,
    required this.apiClient,
    this.initialEmployee,
  });

  final HrisApiClient apiClient;
  final Employee? initialEmployee;

  @override
  State<PredictionSimulatorPage> createState() =>
      _PredictionSimulatorPageState();
}

class _PredictionSimulatorPageState extends State<PredictionSimulatorPage> {
  late int _tenureMonths;
  late int _overtimeHours;
  late double _satisfactionScore;
  late bool _promoted;

  bool _loading = false;
  String? _error;
  SimulationResult? _result;

  @override
  void initState() {
    super.initState();
    final emp = widget.initialEmployee;
    _tenureMonths = emp?.tenureMonths ?? 18;
    _overtimeHours = emp?.overtimeHours ?? 28;
    _satisfactionScore = emp?.satisfactionScore ?? 2.5;
    _promoted = emp?.promotionLast2Yrs ?? false;
    _runSimulation();
  }

  void _applyPreset({
    required int tenure,
    required int overtime,
    required double satisfaction,
    required bool promoted,
  }) {
    setState(() {
      _tenureMonths = tenure;
      _overtimeHours = overtime;
      _satisfactionScore = satisfaction;
      _promoted = promoted;
    });
    _runSimulation();
  }

  Future<void> _runSimulation() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.apiClient.simulatePrediction(
        tenureMonths: _tenureMonths,
        overtimeHours: _overtimeHours,
        satisfactionScore: double.parse(_satisfactionScore.toStringAsFixed(1)),
        promotionLast2Yrs: _promoted,
      );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final emp = widget.initialEmployee;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Simulasi Random Forest'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (emp != null) ...[
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.navy.withValues(alpha: 0.1),
                  foregroundColor: AppColors.navy,
                  child: Text(
                    emp.initials,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                title: Text(
                  'Basis data: ${emp.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${emp.id} • Risiko aktual ${emp.risk} (${emp.riskLabel})',
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          const SectionTitle('Pilih Skenario Uji Cepat'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: AppColors.red,
                ),
                label: const Text('Risiko Tinggi'),
                onPressed: () => _applyPreset(
                  tenure: 14,
                  overtime: 36,
                  satisfaction: 1.9,
                  promoted: false,
                ),
              ),
              ActionChip(
                avatar: const Icon(
                  Icons.trending_flat_rounded,
                  size: 16,
                  color: AppColors.amberDark,
                ),
                label: const Text('Risiko Sedang'),
                onPressed: () => _applyPreset(
                  tenure: 24,
                  overtime: 22,
                  satisfaction: 3.1,
                  promoted: false,
                ),
              ),
              ActionChip(
                avatar: const Icon(
                  Icons.verified_outlined,
                  size: 16,
                  color: AppColors.green,
                ),
                label: const Text('Retensi Ideal'),
                onPressed: () => _applyPreset(
                  tenure: 48,
                  overtime: 6,
                  satisfaction: 4.5,
                  promoted: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle('Parameter Fitur Karyawan'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SliderRow(
                    label: 'Masa kerja',
                    valueText: '$_tenureMonths bulan',
                    value: _tenureMonths.toDouble(),
                    min: 1,
                    max: 120,
                    divisions: 119,
                    onChanged: (v) => setState(() => _tenureMonths = v.round()),
                  ),
                  const SizedBox(height: 8),
                  _SliderRow(
                    label: 'Jam lembur per bulan',
                    valueText: '$_overtimeHours jam',
                    value: _overtimeHours.toDouble(),
                    min: 0,
                    max: 60,
                    divisions: 60,
                    onChanged: (v) =>
                        setState(() => _overtimeHours = v.round()),
                  ),
                  const SizedBox(height: 8),
                  _SliderRow(
                    label: 'Skor kepuasan kerja',
                    valueText: '${_satisfactionScore.toStringAsFixed(1)} / 5.0',
                    value: _satisfactionScore,
                    min: 1.0,
                    max: 5.0,
                    divisions: 40,
                    onChanged: (v) => setState(() => _satisfactionScore = v),
                  ),
                  const Divider(height: 20),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Promosi dalam 2 tahun terakhir',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Status kenaikan jabatan terbaru karyawan',
                    ),
                    value: _promoted,
                    onChanged: (v) => setState(() => _promoted = v),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _loading ? null : _runSimulation,
                    icon: _loading
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      _loading
                          ? 'MENGHITUNG PREDIKSI...'
                          : 'JALANKAN PREDIKSI RANDOM FOREST',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Hasil Estimasi Skenario'),
          if (_error != null)
            Card(
              color: AppColors.red.withValues(alpha: 0.06),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Gagal menjalankan simulasi: $_error',
                  style: const TextStyle(color: AppColors.red),
                ),
              ),
            )
          else if (_result == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else
            _SimulationResultCard(result: _result!),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontSize: 13.5,
              ),
            ),
            Text(
              valueText,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                fontSize: 13.5,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _SimulationResultCard extends StatelessWidget {
  const _SimulationResultCard({required this.result});

  final SimulationResult result;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forRiskLabel(result.riskLabel);
    final textColor = AppColors.forRiskText(result.riskLabel);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${result.riskScore.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          height: 1.05,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Kategori: ${result.riskLabel}',
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                RiskBadge(label: result.riskLabel),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (result.riskScore / 100).clamp(0.0, 1.0),
                minHeight: 9,
                backgroundColor: AppColors.background,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ambang aktif model: Sedang ≥ ${result.mediumRiskThreshold.toStringAsFixed(0)}% • Tinggi ≥ ${result.highRiskThreshold.toStringAsFixed(0)}%',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
            const Divider(height: 24),
            const Text(
              'Rekomendasi Tindakan Retensi',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              result.recommendation,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Faktor Penentu Utama',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            ...result.factors.map((f) => Bullet(f)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Simulasi ini tidak mengubah data karyawan di database. Hasil estimasi Random Forest tetap memerlukan verifikasi oleh staf atau manajer HR.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
