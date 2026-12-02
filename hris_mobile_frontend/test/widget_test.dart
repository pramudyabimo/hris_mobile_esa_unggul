import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hris_mobile_frontend/main.dart';
import 'package:hris_mobile_frontend/models/dashboard_summary.dart';
import 'package:hris_mobile_frontend/models/employee.dart';
import 'package:hris_mobile_frontend/services/api_service.dart';

class FakeHrisApiClient implements HrisApiClient {
  int _followUpCount = 1;

  final List<Employee> _employees = const [
    Employee(
      id: 'EMP-024',
      name: 'Andi Pratama',
      dept: 'Operasional',
      position: 'Staff Operasional',
      tenure: '2 tahun 3 bulan',
      risk: '72%',
      riskLabel: 'Tinggi',
      riskScore: 72.0,
      factors: [
        'Jam lembur tinggi (34 jam/bulan)',
        'Skor kepuasan kerja rendah (2.1/5.0)',
        'Konteks hasil perlu dikonfirmasi oleh HR',
      ],
    ),
    Employee(
      id: 'EMP-031',
      name: 'Budi Santoso',
      dept: 'IT',
      position: 'Junior Developer',
      tenure: '1 tahun 8 bulan',
      risk: '46%',
      riskLabel: 'Sedang',
      riskScore: 46.0,
      factors: [
        'Jam lembur tinggi (22 jam/bulan)',
        'Masa kerja relatif baru (< 2 tahun)',
      ],
    ),
    Employee(
      id: 'EMP-018',
      name: 'Siti Rahma',
      dept: 'Keuangan',
      position: 'Financial Analyst',
      tenure: '4 tahun 1 bulan',
      risk: '18%',
      riskLabel: 'Rendah',
      riskScore: 18.0,
    ),
  ];

  @override
  Future<UserSession> login({
    required String identifier,
    required String password,
  }) async {
    return const UserSession(
      username: 'staf.hr',
      email: 'hr@hris.local',
      fullName: 'Staf HR',
      role: 'Staf HR',
    );
  }

  @override
  Future<DashboardSummary> getDashboard() async {
    return DashboardSummary(
      totalEmployees: _employees.length,
      highRiskCount: 1,
      followUpCount: _followUpCount,
      lowRiskCount: 1,
      distribution: const RiskDistribution(
        lowCount: 1,
        mediumCount: 1,
        highCount: 1,
        lowPercent: 33.3,
        mediumPercent: 33.3,
        highPercent: 33.4,
      ),
    );
  }

  @override
  Future<List<Employee>> getEmployees({String query = ''}) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return _employees;
    return _employees
        .where((e) =>
            e.name.toLowerCase().contains(q) ||
            e.id.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<List<Employee>> getPredictions() async => _employees;

  @override
  Future<Employee> recalculatePrediction(String employeeCode) async {
    return _employees.firstWhere((e) => e.id == employeeCode);
  }

  @override
  Future<void> createFollowUp({
    required String employeeCode,
    required String actionType,
    required String responsible,
    required String followUpDate,
    required String notes,
  }) async {
    _followUpCount++;
  }

  @override
  Future<ReportSummary> getReportSummary() async {
    return ReportSummary(
      totalEmployees: _employees.length,
      lowRiskCount: 1,
      mediumRiskCount: 1,
      highRiskCount: 1,
      totalFollowUps: _followUpCount,
      pendingFollowUps: _followUpCount,
      firestoreSyncEnabled: false,
    );
  }
}

Future<void> _tapNavTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Skenario 1 & 2: Login page renders and navigates to Dashboard',
      (WidgetTester tester) async {
    await tester.pumpWidget(HRISApp(apiClient: FakeHrisApiClient()));

    expect(find.text('HRIS MOBILE'), findsOneWidget);
    expect(find.text('MASUK'), findsOneWidget);

    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    expect(find.text('Halo, Staf HR 👋'), findsOneWidget);
    expect(find.text('Distribusi Risiko Turnover'), findsOneWidget);
  });

  testWidgets('Skenario 3: Bottom navigation switches between all 4 tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(HRISApp(apiClient: FakeHrisApiClient()));
    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    await _tapNavTab(tester, 'Karyawan');
    expect(find.text('Data Karyawan'), findsOneWidget);

    await _tapNavTab(tester, 'Prediksi');
    expect(find.text('Prediksi Turnover'), findsOneWidget);

    await _tapNavTab(tester, 'Laporan');
    expect(find.text('Laporan HRIS'), findsOneWidget);

    await _tapNavTab(tester, 'Beranda');
    expect(find.text('Halo, Staf HR 👋'), findsOneWidget);
  });

  testWidgets('Skenario 4 & 5: Employee search and detail risk view',
      (WidgetTester tester) async {
    await tester.pumpWidget(HRISApp(apiClient: FakeHrisApiClient()));
    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    await _tapNavTab(tester, 'Karyawan');

    await tester.enterText(find.byType(TextField), 'Budi');
    await tester.pumpAndSettle();

    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Andi Pratama'), findsNothing);

    await tester.tap(find.text('Budi Santoso'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Karyawan'), findsOneWidget);
    expect(find.text('Junior Developer'), findsOneWidget);
    expect(find.text('46%'), findsOneWidget);
    expect(find.text('Kategori: Sedang'), findsOneWidget);
  });

  testWidgets(
      'Skenario 6 & 7: Follow-up form validation and database save SnackBar',
      (WidgetTester tester) async {
    await tester.pumpWidget(HRISApp(apiClient: FakeHrisApiClient()));
    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    await _tapNavTab(tester, 'Karyawan');

    await tester.tap(find.text('Andi Pratama'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buat Tindak Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Tindak Lanjut Retensi'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SIMPAN TINDAK LANJUT'));
    await tester.pumpAndSettle();
    expect(find.text('Wajib diisi'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Penanggung jawab'),
      'HR Manager',
    );
    await tester.tap(find.text('SIMPAN TINDAK LANJUT'));
    await tester.pumpAndSettle();

    expect(
      find.text('Catatan tindak lanjut tersimpan ke database.'),
      findsOneWidget,
    );
    expect(find.text('Detail Karyawan'), findsOneWidget);
  });
}
