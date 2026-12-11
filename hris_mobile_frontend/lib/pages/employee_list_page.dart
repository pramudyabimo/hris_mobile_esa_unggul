import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'employee_detail_page.dart';
import 'employee_form_page.dart';

class EmployeeListPage extends StatefulWidget {
  const EmployeeListPage({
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
  State<EmployeeListPage> createState() => _EmployeeListPageState();
}

class _EmployeeListPageState extends State<EmployeeListPage> {
  static const List<String> _riskFilters = ['Semua', 'Tinggi', 'Sedang', 'Rendah'];

  final _searchController = TextEditingController();
  String _selectedRisk = 'Semua';
  String _selectedDept = 'Semua';
  List<String> _departments = ['Semua'];
  late Future<List<Employee>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getEmployees();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final list = await widget.apiClient.getDepartments(activeOnly: true);
      if (!mounted) return;
      setState(() {
        _departments = ['Semua', ...list.map((d) => d.name)];
        if (!_departments.contains(_selectedDept)) {
          _selectedDept = 'Semua';
        }
      });
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant EmployeeListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadDepartments();
      _reload();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = widget.apiClient.getEmployees(
        query: _searchController.text.trim(),
        dept: _selectedDept == 'Semua' ? '' : _selectedDept,
        riskLabel: _selectedRisk == 'Semua' ? '' : _selectedRisk,
      );
    });
  }

  Future<void> _openCreateEmployee() async {
    final created = await Navigator.push<Employee>(
      context,
      MaterialPageRoute(
        builder: (_) => EmployeeFormPage(apiClient: widget.apiClient),
      ),
    );
    if (created != null) {
      widget.onDataChanged();
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Karyawan'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateEmployee,
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => _reload(),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Cari nama atau ID karyawan',
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _reload();
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _riskFilters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final filter = _riskFilters[index];
                final selected = _selectedRisk == filter;
                return ChoiceChip(
                  label: Text(
                    filter,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.textPrimary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppColors.navy,
                  checkmarkColor: Colors.white,
                  onSelected: (_) {
                    setState(() => _selectedRisk = filter);
                    _reload();
                  },
                );
              },
            ),
          ),
          if (_departments.length > 1) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _departments.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final dept = _departments[index];
                  final selected = _selectedDept == dept;
                  return FilterChip(
                    label: Text(
                      dept,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected ? Colors.white : AppColors.textPrimary,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    selected: selected,
                    selectedColor: AppColors.navy,
                    checkmarkColor: Colors.white,
                    onSelected: (_) {
                      setState(() => _selectedDept = dept);
                      _reload();
                    },
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: FutureBuilder<List<Employee>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorStateView(
                    message: 'Gagal memuat karyawan:\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }

                final list = snapshot.data ?? const [];
                if (list.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.person_search_rounded,
                    title: 'Karyawan tidak ditemukan',
                    subtitle: 'Coba ubah kata kunci pencarian atau filter risiko.',
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final employee = list[index];
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.navy.withValues(alpha: 0.1),
                            foregroundColor: AppColors.navy,
                            child: Text(
                              employee.initials,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          title: Text(
                            employee.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${employee.id} • ${employee.dept} • ${employee.position}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          trailing: RiskBadge(
                            label: employee.riskLabel,
                            scoreText: employee.risk,
                          ),
                          onTap: () async {
                            await Navigator.push(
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
                            );
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
