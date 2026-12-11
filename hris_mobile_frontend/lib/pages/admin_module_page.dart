import 'package:flutter/material.dart';

import '../models/master_data.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class AdminModulePage extends StatefulWidget {
  const AdminModulePage({
    super.key,
    required this.apiClient,
    required this.refreshToken,
    required this.onDataChanged,
    this.onOpenFollowUps,
    this.onOpenNotifications,
  });

  final HrisApiClient apiClient;
  final int refreshToken;
  final VoidCallback onDataChanged;
  final VoidCallback? onOpenFollowUps;
  final VoidCallback? onOpenNotifications;

  @override
  State<AdminModulePage> createState() => _AdminModulePageState();
}

class _AdminModulePageState extends State<AdminModulePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  late Future<AdminOverview> _overviewFuture;
  late Future<List<DepartmentItem>> _deptFuture;
  late Future<List<PositionItem>> _posFuture;
  late Future<List<ActionTypeItem>> _actionFuture;
  late Future<List<AdminUserItem>> _usersFuture;
  late Future<ModelSettingItem> _modelSettingFuture;

  int _masterSegment = 0; // 0: Departemen, 1: Jabatan, 2: Jenis Tindakan
  bool _recalculatingAll = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant AdminModulePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadAll();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadAll() {
    setState(() {
      _overviewFuture = widget.apiClient.getAdminOverview();
      _deptFuture = widget.apiClient.getDepartments();
      _posFuture = widget.apiClient.getPositions();
      _actionFuture = widget.apiClient.getActionTypes();
      _usersFuture = widget.apiClient.getAdminUsers();
      _modelSettingFuture = widget.apiClient.getModelSettings();
    });
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _recalculateAll() async {
    setState(() => _recalculatingAll = true);
    try {
      final res = await widget.apiClient.recalculateAllPredictions();
      widget.onDataChanged();
      _loadAll();
      _showMessage(res.message);
    } catch (e) {
      _showMessage('Gagal menghitung ulang massal: $e');
    } finally {
      if (mounted) setState(() => _recalculatingAll = false);
    }
  }

  Future<void> _showBroadcastDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String category = 'info';

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Kirim Broadcast Notifikasi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Judul notifikasi'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bodyCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Isi pesan'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: const [
                    DropdownMenuItem(value: 'info', child: Text('Informasi')),
                    DropdownMenuItem(
                      value: 'high_risk',
                      child: Text('Peringatan Risiko'),
                    ),
                    DropdownMenuItem(
                      value: 'follow_up',
                      child: Text('Tindak Lanjut'),
                    ),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => category = v ?? 'info'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().length < 2 ||
                    bodyCtrl.text.trim().length < 2) {
                  return;
                }
                await widget.apiClient.sendNotification(
                  title: titleCtrl.text.trim(),
                  body: bodyCtrl.text.trim(),
                  category: category,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );

    if (sent == true) {
      widget.onDataChanged();
      _loadAll();
      _showMessage('Broadcast notifikasi berhasil dikirim.');
    }
  }

  // -------------------------------------------------------------------------
  // Dialogs for Master Data CRUD
  // -------------------------------------------------------------------------

  Future<void> _showDepartmentDialog({DepartmentItem? existing}) async {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? 'Tambah Departemen' : 'Ubah Departemen',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Kode (misal: ENG)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama departemen'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              if (codeCtrl.text.trim().length < 2 ||
                  nameCtrl.text.trim().length < 2) {
                return;
              }
              try {
                if (existing == null) {
                  await widget.apiClient.createDepartment(
                    code: codeCtrl.text.trim().toUpperCase(),
                    name: nameCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                  );
                } else {
                  await widget.apiClient.updateDepartment(
                    id: existing.id,
                    code: codeCtrl.text.trim().toUpperCase(),
                    name: nameCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                _showMessage('Gagal menyimpan departemen: $e');
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved == true) {
      widget.onDataChanged();
      _loadAll();
      _showMessage('Master departemen berhasil diperbarui.');
    }
  }

  Future<void> _showPositionDialog({
    PositionItem? existing,
    required List<DepartmentItem> departments,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final deptNames = departments.map((d) => d.name).toList();
    if (deptNames.isEmpty) deptNames.add('Operasional');
    String selectedDept = existing != null && deptNames.contains(existing.departmentName)
        ? existing.departmentName
        : deptNames.first;
    String level = existing?.level ?? 'Staff';
    const levels = ['Junior', 'Staff', 'Specialist', 'Senior', 'Supervisor', 'Manager'];
    if (!levels.contains(level)) level = 'Staff';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Jabatan' : 'Ubah Jabatan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nama jabatan'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedDept,
                  decoration: const InputDecoration(labelText: 'Departemen'),
                  items: deptNames
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) =>
                      setDialogState(() => selectedDept = v ?? selectedDept),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: const InputDecoration(labelText: 'Tingkat / Level'),
                  items: levels
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => level = v ?? level),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().length < 2) return;
                try {
                  if (existing == null) {
                    await widget.apiClient.createPosition(
                      name: nameCtrl.text.trim(),
                      departmentName: selectedDept,
                      level: level,
                    );
                  } else {
                    await widget.apiClient.updatePosition(
                      id: existing.id,
                      name: nameCtrl.text.trim(),
                      departmentName: selectedDept,
                      level: level,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  _showMessage('Gagal menyimpan jabatan: $e');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      widget.onDataChanged();
      _loadAll();
      _showMessage('Master jabatan berhasil diperbarui.');
    }
  }

  Future<void> _showActionTypeDialog({ActionTypeItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String priority = existing?.defaultPriority ?? 'Sedang';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null
                ? 'Tambah Jenis Tindakan'
                : 'Ubah Jenis Tindakan',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama tindakan retensi',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Deskripsi'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: const InputDecoration(
                    labelText: 'Prioritas default',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Tinggi', child: Text('Tinggi')),
                    DropdownMenuItem(value: 'Sedang', child: Text('Sedang')),
                    DropdownMenuItem(value: 'Rendah', child: Text('Rendah')),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => priority = v ?? priority),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().length < 2) return;
                try {
                  if (existing == null) {
                    await widget.apiClient.createActionType(
                      name: nameCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      defaultPriority: priority,
                    );
                  } else {
                    await widget.apiClient.updateActionType(
                      id: existing.id,
                      name: nameCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      defaultPriority: priority,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  _showMessage('Gagal menyimpan jenis tindakan: $e');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      widget.onDataChanged();
      _loadAll();
      _showMessage('Master jenis tindakan berhasil diperbarui.');
    }
  }

  Future<void> _showUserDialog({AdminUserItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final passCtrl = TextEditingController();
    String role = existing?.role ?? 'Staf HR';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Pengguna' : 'Ubah Peran Pengguna'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama lengkap'),
                ),
                const SizedBox(height: 12),
                if (existing == null) ...[
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Kata sandi awal (min. 6 karakter)',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Peran akses'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Admin Sistem',
                      child: Text('Admin Sistem'),
                    ),
                    DropdownMenuItem(value: 'Staf HR', child: Text('Staf HR')),
                    DropdownMenuItem(
                      value: 'Manajer HR',
                      child: Text('Manajer HR'),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => role = v ?? role),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().length < 2) return;
                try {
                  if (existing == null) {
                    if (!emailCtrl.text.contains('@') ||
                        passCtrl.text.length < 6) {
                      return;
                    }
                    await widget.apiClient.createAdminUser(
                      fullName: nameCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      password: passCtrl.text,
                      role: role,
                    );
                  } else {
                    await widget.apiClient.updateAdminUser(
                      id: existing.id,
                      fullName: nameCtrl.text.trim(),
                      role: role,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  _showMessage('Gagal menyimpan pengguna: $e');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      _loadAll();
      _showMessage('Data pengguna berhasil diperbarui.');
    }
  }

  // -------------------------------------------------------------------------
  // Tab Builders
  // -------------------------------------------------------------------------

  Widget _buildOverviewTab() {
    return FutureBuilder<AdminOverview>(
      future: _overviewFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            message: 'Gagal memuat ringkasan admin:\n${snapshot.error}',
            onRetry: _loadAll,
          );
        }
        final data = snapshot.data!;
        return RefreshIndicator(
          onRefresh: () async => _loadAll(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              const SectionTitle('Ringkasan Data Master'),
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'Departemen',
                      value: '${data.departmentsCount}',
                      icon: Icons.apartment_rounded,
                      color: AppColors.navy,
                      onTap: () {
                        setState(() => _masterSegment = 0);
                        _tabController.animateTo(1);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      label: 'Jabatan',
                      value: '${data.positionsCount}',
                      icon: Icons.work_outline_rounded,
                      color: AppColors.blue,
                      onTap: () {
                        setState(() => _masterSegment = 1);
                        _tabController.animateTo(1);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'Jenis Tindakan',
                      value: '${data.actionTypesCount}',
                      icon: Icons.checklist_rounded,
                      color: AppColors.green,
                      onTap: () {
                        setState(() => _masterSegment = 2);
                        _tabController.animateTo(1);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      label: 'Pengguna',
                      value: '${data.usersCount}',
                      icon: Icons.admin_panel_settings_outlined,
                      color: AppColors.amberDark,
                      onTap: () => _tabController.animateTo(2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const SectionTitle('Kelola Data Transaksi'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.assignment_turned_in_outlined,
                        color: AppColors.amberDark,
                      ),
                      title: const Text(
                        'Transaksi Tindak Lanjut Retensi',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${data.followUpsCount} catatan tersimpan'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.onOpenFollowUps,
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.auto_graph_rounded,
                        color: AppColors.blue,
                      ),
                      title: const Text(
                        'Hitung Ulang Massal Random Forest',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Akurasi model ${data.modelAccuracy.toStringAsFixed(1)}% • ${data.predictionsCount} log prediksi',
                      ),
                      trailing: _recalculatingAll
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_circle_outline_rounded),
                      onTap: _recalculatingAll ? null : _recalculateAll,
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.campaign_outlined,
                        color: AppColors.red,
                      ),
                      title: const Text(
                        'Broadcast Notifikasi & Log FCM',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${data.notificationsCount} notifikasi tercatat',
                      ),
                      trailing: const Icon(Icons.send_rounded, size: 18),
                      onTap: _showBroadcastDialog,
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.notifications_outlined,
                        color: AppColors.navy,
                      ),
                      title: const Text(
                        'Buka Pusat Notifikasi',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Kelola status baca dan hapus log notifikasi',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.onOpenNotifications,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                color: data.firestoreSyncEnabled
                    ? AppColors.green.withValues(alpha: 0.06)
                    : AppColors.surface,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        data.firestoreSyncEnabled
                            ? Icons.cloud_done_outlined
                            : Icons.storage_outlined,
                        color: data.firestoreSyncEnabled
                            ? AppColors.green
                            : AppColors.navy,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          data.firestoreSyncEnabled
                              ? 'Sinkronisasi paralel Cloud Firestore aktif untuk seluruh Data Master dan Transaksi.'
                              : 'Mode database lokal/PostgreSQL aktif. Seluruh Data Master dan konfigurasi model dikelola dinamis dari backend.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMasterTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(
                        'Departemen',
                        style: TextStyle(
                          color: _masterSegment == 0
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: _masterSegment == 0
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _masterSegment == 0,
                      selectedColor: AppColors.navy,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => setState(() => _masterSegment = 0),
                    ),
                    ChoiceChip(
                      label: Text(
                        'Jabatan',
                        style: TextStyle(
                          color: _masterSegment == 1
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: _masterSegment == 1
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _masterSegment == 1,
                      selectedColor: AppColors.navy,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => setState(() => _masterSegment = 1),
                    ),
                    ChoiceChip(
                      label: Text(
                        'Tindakan',
                        style: TextStyle(
                          color: _masterSegment == 2
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: _masterSegment == 2
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _masterSegment == 2,
                      selectedColor: AppColors.navy,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => setState(() => _masterSegment = 2),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                ),
                tooltip: 'Tambah data master',
                onPressed: () async {
                  if (_masterSegment == 0) {
                    await _showDepartmentDialog();
                  } else if (_masterSegment == 1) {
                    final depts = await widget.apiClient.getDepartments();
                    await _showPositionDialog(departments: depts);
                  } else {
                    await _showActionTypeDialog();
                  }
                },
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: _masterSegment == 0
              ? _buildDepartmentList()
              : _masterSegment == 1
                  ? _buildPositionList()
                  : _buildActionTypeList(),
        ),
      ],
    );
  }

  Widget _buildDepartmentList() {
    return FutureBuilder<List<DepartmentItem>>(
      future: _deptFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            message: 'Gagal memuat departemen:\n${snapshot.error}',
            onRetry: _loadAll,
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.apartment_outlined,
            title: 'Belum ada master departemen',
            subtitle: 'Tekan tombol + untuk menambahkan departemen baru.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.navy.withValues(alpha: 0.1),
                  foregroundColor: AppColors.navy,
                  child: Text(
                    item.code,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${item.employeeCount} karyawan${item.description.isNotEmpty ? ' • ${item.description}' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await _showDepartmentDialog(existing: item);
                    } else if (action == 'delete') {
                      await widget.apiClient.deleteDepartment(item.id);
                      widget.onDataChanged();
                      _loadAll();
                      _showMessage('Departemen ${item.name} dihapus.');
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPositionList() {
    return FutureBuilder<List<PositionItem>>(
      future: _posFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            message: 'Gagal memuat jabatan:\n${snapshot.error}',
            onRetry: _loadAll,
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.work_outline_rounded,
            title: 'Belum ada master jabatan',
            subtitle: 'Tekan tombol + untuk menambahkan jabatan baru.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
              child: ListTile(
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${item.departmentName} • Level: ${item.level}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      final depts = await widget.apiClient.getDepartments();
                      await _showPositionDialog(
                        existing: item,
                        departments: depts,
                      );
                    } else if (action == 'delete') {
                      await widget.apiClient.deletePosition(item.id);
                      widget.onDataChanged();
                      _loadAll();
                      _showMessage('Jabatan ${item.name} dihapus.');
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildActionTypeList() {
    return FutureBuilder<List<ActionTypeItem>>(
      future: _actionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            message: 'Gagal memuat jenis tindakan:\n${snapshot.error}',
            onRetry: _loadAll,
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.checklist_rounded,
            title: 'Belum ada master tindakan retensi',
            subtitle: 'Tekan tombol + untuk menambahkan jenis tindakan.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
              child: ListTile(
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  item.description.isNotEmpty
                      ? item.description
                      : 'Prioritas default: ${item.defaultPriority}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RiskBadge(label: item.defaultPriority),
                    PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await _showActionTypeDialog(existing: item);
                        } else if (action == 'delete') {
                          await widget.apiClient.deleteActionType(item.id);
                          widget.onDataChanged();
                          _loadAll();
                          _showMessage('Jenis tindakan ${item.name} dihapus.');
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Ubah')),
                        PopupMenuItem(value: 'delete', child: Text('Hapus')),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUsersTab() {
    return FutureBuilder<List<AdminUserItem>>(
      future: _usersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            message: 'Gagal memuat pengguna:\n${snapshot.error}',
            onRetry: _loadAll,
          );
        }
        final users = snapshot.data ?? const [];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${users.length} akun terdaftar',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _showUserDialog(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Tambah Akun'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...users.map((u) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.navy.withValues(alpha: 0.1),
                      foregroundColor: AppColors.navy,
                      child: const Icon(Icons.person_outline_rounded, size: 20),
                    ),
                    title: Text(
                      u.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${u.email} • @${u.username}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(label: u.role, color: AppColors.navy),
                        PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'edit') {
                              await _showUserDialog(existing: u);
                            } else if (action == 'delete') {
                              try {
                                await widget.apiClient.deleteAdminUser(u.id);
                                _loadAll();
                                _showMessage('Akun ${u.email} dihapus.');
                              } catch (e) {
                                _showMessage('$e');
                              }
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Ubah Peran'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus Akun'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _buildModelConfigTab() {
    return FutureBuilder<ModelSettingItem>(
      future: _modelSettingFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            message: 'Gagal memuat konfigurasi model:\n${snapshot.error}',
            onRetry: _loadAll,
          );
        }
        return _ModelConfigForm(
          initial: snapshot.data!,
          apiClient: widget.apiClient,
          onSaved: () {
            widget.onDataChanged();
            _loadAll();
          },
          onRecalculateAll: _recalculateAll,
          recalculating: _recalculatingAll,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Modul Admin'),
        actions: [
          IconButton(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: false,
          labelColor: AppColors.navy,
          unselectedLabelColor: AppColors.textMuted,
          indicatorColor: AppColors.navy,
          tabs: const [
            Tab(text: 'Ringkasan'),
            Tab(text: 'Master'),
            Tab(text: 'Pengguna'),
            Tab(text: 'Model ML'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildMasterTab(),
          _buildUsersTab(),
          _buildModelConfigTab(),
        ],
      ),
    );
  }
}

class _ModelConfigForm extends StatefulWidget {
  const _ModelConfigForm({
    required this.initial,
    required this.apiClient,
    required this.onSaved,
    required this.onRecalculateAll,
    required this.recalculating,
  });

  final ModelSettingItem initial;
  final HrisApiClient apiClient;
  final VoidCallback onSaved;
  final VoidCallback onRecalculateAll;
  final bool recalculating;

  @override
  State<_ModelConfigForm> createState() => _ModelConfigFormState();
}

class _ModelConfigFormState extends State<_ModelConfigForm> {
  late int _nEstimators;
  late int _maxDepth;
  late double _highThreshold;
  late double _mediumThreshold;
  late int _overtimeWarning;
  late double _lowSatisfaction;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  void _syncFromWidget() {
    _nEstimators = widget.initial.nEstimators;
    _maxDepth = widget.initial.maxDepth;
    _highThreshold = widget.initial.highRiskThreshold;
    _mediumThreshold = widget.initial.mediumRiskThreshold;
    _overtimeWarning = widget.initial.overtimeWarningHours;
    _lowSatisfaction = widget.initial.lowSatisfactionThreshold;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.apiClient.updateModelSettings(
        nEstimators: _nEstimators,
        maxDepth: _maxDepth,
        highRiskThreshold: _highThreshold,
        mediumRiskThreshold: _mediumThreshold,
        overtimeWarningHours: _overtimeWarning,
        lowSatisfactionThreshold:
            double.parse(_lowSatisfaction.toStringAsFixed(1)),
      );
      widget.onSaved();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Konfigurasi disimpan dan model Random Forest berhasil dilatih ulang.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan konfigurasi: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const SectionTitle('Hyperparameter & Ambang Batas Random Forest'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ConfigSlider(
                  label: 'Jumlah Pohon (n_estimators)',
                  valueText: '$_nEstimators',
                  value: _nEstimators.toDouble(),
                  min: 20,
                  max: 300,
                  divisions: 28,
                  onChanged: (v) => setState(() => _nEstimators = v.round()),
                ),
                _ConfigSlider(
                  label: 'Kedalaman Maksimum (max_depth)',
                  valueText: '$_maxDepth',
                  value: _maxDepth.toDouble(),
                  min: 2,
                  max: 15,
                  divisions: 13,
                  onChanged: (v) => setState(() => _maxDepth = v.round()),
                ),
                const Divider(height: 20),
                _ConfigSlider(
                  label: 'Ambang Risiko Tinggi',
                  valueText: '≥ ${_highThreshold.toStringAsFixed(0)}%',
                  value: _highThreshold,
                  min: 50,
                  max: 85,
                  divisions: 35,
                  onChanged: (v) => setState(() {
                    _highThreshold = v.roundToDouble();
                    if (_mediumThreshold >= _highThreshold) {
                      _mediumThreshold = _highThreshold - 10;
                    }
                  }),
                ),
                _ConfigSlider(
                  label: 'Ambang Risiko Sedang',
                  valueText: '≥ ${_mediumThreshold.toStringAsFixed(0)}%',
                  value: _mediumThreshold,
                  min: 20,
                  max: 65,
                  divisions: 45,
                  onChanged: (v) => setState(() {
                    final next = v.roundToDouble();
                    _mediumThreshold =
                        next >= _highThreshold ? _highThreshold - 5 : next;
                  }),
                ),
                const Divider(height: 20),
                _ConfigSlider(
                  label: 'Batas Peringatan Lembur',
                  valueText: '≥ $_overtimeWarning jam/bln',
                  value: _overtimeWarning.toDouble(),
                  min: 8,
                  max: 45,
                  divisions: 37,
                  onChanged: (v) =>
                      setState(() => _overtimeWarning = v.round()),
                ),
                _ConfigSlider(
                  label: 'Batas Kepuasan Rendah',
                  valueText: '≤ ${_lowSatisfaction.toStringAsFixed(1)} / 5.0',
                  value: _lowSatisfaction,
                  min: 1.5,
                  max: 4.0,
                  divisions: 25,
                  onChanged: (v) => setState(() => _lowSatisfaction = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.tune_rounded),
          label: Text(
            _saving
                ? 'MELATIH ULANG MODEL...'
                : 'SIMPAN & LATIH ULANG RANDOM FOREST',
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: widget.recalculating ? null : widget.onRecalculateAll,
          icon: const Icon(Icons.auto_graph_rounded),
          label: Text(
            widget.recalculating
                ? 'Menghitung ulang semua karyawan...'
                : 'Hitung Ulang Semua Karyawan',
          ),
        ),
      ],
    );
  }
}

class _ConfigSlider extends StatelessWidget {
  const _ConfigSlider({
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
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              valueText,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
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
