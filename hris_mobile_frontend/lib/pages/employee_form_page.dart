import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../models/master_data.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class EmployeeFormPage extends StatefulWidget {
  const EmployeeFormPage({
    super.key,
    required this.apiClient,
    this.existingEmployee,
  });

  final HrisApiClient apiClient;
  final Employee? existingEmployee;

  @override
  State<EmployeeFormPage> createState() => _EmployeeFormPageState();
}

class _EmployeeFormPageState extends State<EmployeeFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _positionController;
  late final TextEditingController _tenureController;
  late final TextEditingController _overtimeController;

  List<String> _departments = [];
  List<PositionItem> _positions = [];
  bool _loadingMaster = true;

  String _dept = '';
  double _satisfaction = 3.5;
  bool _promoted = false;
  bool _submitting = false;

  bool get _isEditing => widget.existingEmployee != null;

  @override
  void initState() {
    super.initState();
    final emp = widget.existingEmployee;
    _codeController = TextEditingController(text: emp?.id ?? 'EMP-');
    _nameController = TextEditingController(text: emp?.name ?? '');
    _positionController = TextEditingController(text: emp?.position ?? '');
    _tenureController = TextEditingController(
      text: (emp?.tenureMonths ?? 18).toString(),
    );
    _overtimeController = TextEditingController(
      text: (emp?.overtimeHours ?? 14).toString(),
    );
    _dept = emp?.dept ?? '';
    _satisfaction = emp?.satisfactionScore ?? 3.5;
    _promoted = emp?.promotionLast2Yrs ?? false;
    _loadMasterData();
  }

  Future<void> _loadMasterData() async {
    try {
      final results = await Future.wait([
        widget.apiClient.getDepartments(activeOnly: true),
        widget.apiClient.getPositions(activeOnly: true),
      ]);
      final depts = (results[0] as List<DepartmentItem>)
          .map((d) => d.name)
          .toList();
      final positions = results[1] as List<PositionItem>;

      if (_dept.isNotEmpty && !depts.contains(_dept)) {
        depts.insert(0, _dept);
      }
      if (mounted) {
        setState(() {
          _departments = depts.isEmpty ? ['Operasional'] : depts;
          _positions = positions;
          if (_dept.isEmpty) _dept = _departments.first;
          _loadingMaster = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _departments = _dept.isNotEmpty ? [_dept] : ['Operasional'];
          if (_dept.isEmpty) _dept = _departments.first;
          _loadingMaster = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _positionController.dispose();
    _tenureController.dispose();
    _overtimeController.dispose();
    super.dispose();
  }

  List<PositionItem> get _positionsForSelectedDept {
    final matching = _positions
        .where((p) => p.departmentName.toLowerCase() == _dept.toLowerCase())
        .toList();
    return matching.isNotEmpty ? matching : _positions;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      final tenureMonths = int.parse(_tenureController.text.trim());
      final overtimeHours = int.parse(_overtimeController.text.trim());

      final Employee saved;
      if (_isEditing) {
        saved = await widget.apiClient.updateEmployee(
          employeeCode: widget.existingEmployee!.id,
          name: _nameController.text.trim(),
          dept: _dept,
          position: _positionController.text.trim(),
          tenureMonths: tenureMonths,
          overtimeHours: overtimeHours,
          satisfactionScore: double.parse(_satisfaction.toStringAsFixed(1)),
          promotionLast2Yrs: _promoted,
        );
      } else {
        saved = await widget.apiClient.createEmployee(
          employeeCode: _codeController.text.trim().toUpperCase(),
          name: _nameController.text.trim(),
          dept: _dept,
          position: _positionController.text.trim(),
          tenureMonths: tenureMonths,
          overtimeHours: overtimeHours,
          satisfactionScore: double.parse(_satisfaction.toStringAsFixed(1)),
          promotionLast2Yrs: _promoted,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Data karyawan diperbarui & prediksi Random Forest dihitung ulang.'
                : 'Karyawan ${saved.name} ditambahkan dengan risiko ${saved.risk} (${saved.riskLabel}).',
          ),
        ),
      );
      Navigator.pop(context, saved);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan data karyawan: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final posSuggestions = _positionsForSelectedDept;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Data Karyawan' : 'Tambah Karyawan'),
      ),
      body: _loadingMaster
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const SectionTitle('Identitas Karyawan'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _codeController,
                            enabled: !_isEditing,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'ID Karyawan (contoh: EMP-088)',
                            ),
                            validator: (v) => v == null || v.trim().length < 3
                                ? 'ID karyawan minimal 3 karakter'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nama lengkap',
                            ),
                            validator: (v) => v == null || v.trim().length < 2
                                ? 'Nama lengkap wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: _dept,
                            decoration: const InputDecoration(
                              labelText: 'Departemen (Master Data)',
                            ),
                            items: _departments
                                .map(
                                  (d) => DropdownMenuItem(
                                    value: d,
                                    child: Text(d),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _dept = v ?? _dept),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _positionController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Jabatan',
                            ),
                            validator: (v) => v == null || v.trim().length < 2
                                ? 'Jabatan wajib diisi'
                                : null,
                          ),
                          if (posSuggestions.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: posSuggestions.take(6).map((p) {
                                return ActionChip(
                                  label: Text(
                                    p.name,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: () {
                                    setState(
                                      () => _positionController.text = p.name,
                                    );
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionTitle('Parameter Prediksi Random Forest'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _tenureController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Masa kerja (bulan)',
                                  ),
                                  validator: (v) {
                                    final parsed =
                                        int.tryParse(v?.trim() ?? '');
                                    if (parsed == null ||
                                        parsed < 0 ||
                                        parsed > 600) {
                                      return 'Isi 0–600';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _overtimeController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Lembur (jam/bln)',
                                  ),
                                  validator: (v) {
                                    final parsed =
                                        int.tryParse(v?.trim() ?? '');
                                    if (parsed == null ||
                                        parsed < 0 ||
                                        parsed > 120) {
                                      return 'Isi 0–120';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Skor kepuasan kerja',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '${_satisfaction.toStringAsFixed(1)} / 5.0',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: _satisfaction,
                            min: 1.0,
                            max: 5.0,
                            divisions: 40,
                            label: _satisfaction.toStringAsFixed(1),
                            onChanged: (v) =>
                                setState(() => _satisfaction = v),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Promosi dalam 2 tahun terakhir'),
                            subtitle: const Text(
                              'Mempengaruhi estimasi probabilitas retensi',
                            ),
                            value: _promoted,
                            onChanged: (v) => setState(() => _promoted = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      _submitting
                          ? 'MENYIMPAN...'
                          : (_isEditing
                              ? 'SIMPAN PERUBAHAN'
                              : 'SIMPAN & HITUNG RISIKO'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
