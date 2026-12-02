import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/api_service.dart';

class FollowUpPage extends StatefulWidget {
  const FollowUpPage({
    super.key,
    required this.employee,
    required this.apiClient,
  });

  final Employee employee;
  final HrisApiClient apiClient;

  @override
  State<FollowUpPage> createState() => _FollowUpPageState();
}

class _FollowUpPageState extends State<FollowUpPage> {
  static const List<String> _actionTypes = [
    'Wawancara retensi',
    'Pengembangan karier',
    'Evaluasi beban kerja',
    'Review kompensasi',
    'Lainnya',
  ];

  static const List<String> _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  final _formKey = GlobalKey<FormState>();
  final _responsibleController = TextEditingController();
  final _noteController = TextEditingController();

  String _action = _actionTypes.first;
  String _date = '24 November 2026';
  bool _submitting = false;

  @override
  void dispose() {
    _responsibleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = '${picked.day} ${_months[picked.month - 1]} ${picked.year}';
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await widget.apiClient.createFollowUp(
        employeeCode: widget.employee.id,
        actionType: _action,
        responsible: _responsibleController.text.trim(),
        followUpDate: _date,
        notes: _noteController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Catatan tindak lanjut tersimpan ke database.'),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan tindak lanjut: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tindak Lanjut Retensi')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                title: Text(widget.employee.name),
                subtitle: Text(widget.employee.id),
                leading: const Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _action,
              decoration: const InputDecoration(
                labelText: 'Jenis tindakan',
                border: OutlineInputBorder(),
              ),
              items: _actionTypes
                  .map(
                    (type) => DropdownMenuItem(value: type, child: Text(type)),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _action = value ?? _action),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _responsibleController,
              decoration: const InputDecoration(
                labelText: 'Penanggung jawab',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Tanggal tindak lanjut',
                border: OutlineInputBorder(),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(_date)),
                  TextButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today),
                    label: const Text('Pilih'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Catatan',
                hintText: 'Tuliskan catatan tindak lanjut...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: const Icon(Icons.save),
              label: Text(
                _submitting ? 'MENYIMPAN...' : 'SIMPAN TINDAK LANJUT',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
