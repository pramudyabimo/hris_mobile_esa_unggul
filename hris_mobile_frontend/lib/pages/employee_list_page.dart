import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/api_service.dart';
import 'employee_detail_page.dart';

class EmployeeListPage extends StatefulWidget {
  const EmployeeListPage({
    super.key,
    required this.apiClient,
    required this.onDataChanged,
  });

  final HrisApiClient apiClient;
  final VoidCallback onDataChanged;

  @override
  State<EmployeeListPage> createState() => _EmployeeListPageState();
}

class _EmployeeListPageState extends State<EmployeeListPage> {
  final _searchController = TextEditingController();
  late Future<List<Employee>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getEmployees();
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
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Data Karyawan')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => _reload(),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari nama atau ID karyawan',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Employee>>(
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
                        Text('Gagal memuat karyawan:\n${snapshot.error}',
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

                final list = snapshot.data ?? const [];
                if (list.isEmpty) {
                  return const Center(
                    child: Text('Karyawan tidak ditemukan.'),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final employee = list[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text(employee.initials)),
                        title: Text(employee.name),
                        subtitle: Text('${employee.id} • ${employee.dept}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EmployeeDetailPage(
                                employee: employee,
                                apiClient: widget.apiClient,
                                onDataChanged: widget.onDataChanged,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
