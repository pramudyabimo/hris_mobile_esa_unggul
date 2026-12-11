import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hris_mobile_frontend/main.dart';
import 'package:hris_mobile_frontend/models/dashboard_summary.dart';
import 'package:hris_mobile_frontend/models/employee.dart';
import 'package:hris_mobile_frontend/services/api_service.dart';
import 'package:hris_mobile_frontend/services/auth_service.dart';
import 'package:hris_mobile_frontend/services/firestore_service.dart';
import 'package:hris_mobile_frontend/services/notification_service.dart';

class FakeHrisApiClient implements HrisApiClient {
  int _nextFollowUpId = 2;
  int _nextNotifId = 2;

  final List<Employee> _employees = [
    const Employee(
      id: 'EMP-024',
      name: 'Andi Pratama',
      dept: 'Operasional',
      position: 'Staff Operasional',
      tenure: '2 tahun 3 bulan',
      tenureMonths: 27,
      risk: '72%',
      riskLabel: 'Tinggi',
      riskScore: 72.0,
      overtimeHours: 34,
      satisfactionScore: 2.1,
      promotionLast2Yrs: false,
      factors: [
        'Jam lembur tinggi (34 jam/bulan)',
        'Skor kepuasan kerja rendah (2.1/5.0)',
        'Konteks hasil perlu dikonfirmasi oleh HR',
      ],
    ),
    const Employee(
      id: 'EMP-031',
      name: 'Budi Santoso',
      dept: 'IT',
      position: 'Junior Developer',
      tenure: '1 tahun 8 bulan',
      tenureMonths: 20,
      risk: '46%',
      riskLabel: 'Sedang',
      riskScore: 46.0,
      overtimeHours: 22,
      satisfactionScore: 3.1,
      promotionLast2Yrs: false,
      factors: [
        'Jam lembur tinggi (22 jam/bulan)',
        'Masa kerja relatif baru (< 2 tahun)',
      ],
    ),
    const Employee(
      id: 'EMP-018',
      name: 'Siti Rahma',
      dept: 'Keuangan',
      position: 'Financial Analyst',
      tenure: '4 tahun 1 bulan',
      tenureMonths: 49,
      risk: '18%',
      riskLabel: 'Rendah',
      riskScore: 18.0,
      overtimeHours: 6,
      satisfactionScore: 4.3,
      promotionLast2Yrs: true,
    ),
  ];

  final List<FollowUpItem> _followUps = [
    const FollowUpItem(
      id: 1,
      employeeCode: 'EMP-024',
      employeeName: 'Andi Pratama',
      actionType: 'Wawancara retensi',
      responsible: 'Manajer HR',
      followUpDate: '24 November 2026',
      notes: 'Evaluasi jam lembur',
      status: 'Terjadwal',
    ),
  ];

  final List<NotificationItem> _notifications = [
    const NotificationItem(
      id: 1,
      title: 'Peringatan Risiko Tinggi',
      body: 'Andi Pratama (EMP-024) memiliki estimasi risiko 72%.',
      category: 'high_risk',
      employeeCode: 'EMP-024',
      isRead: false,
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
      emailVerified: true,
    );
  }

  @override
  Future<UserSession> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? firebaseUid,
    bool emailVerified = false,
  }) async {
    return UserSession(
      username: email.split('@').first,
      email: email,
      fullName: fullName,
      role: role,
      uid: firebaseUid,
      emailVerified: emailVerified,
      authProvider: 'firebase_email',
    );
  }

  @override
  Future<UserSession> syncFirebaseUser({
    required String uid,
    required String email,
    required String fullName,
    String role = 'Staf HR',
    bool emailVerified = false,
  }) async {
    return UserSession(
      username: email.split('@').first,
      email: email,
      fullName: fullName,
      role: role,
      uid: uid,
      emailVerified: emailVerified,
      authProvider: 'google',
    );
  }

  @override
  Future<DashboardSummary> getDashboard() async {
    return DashboardSummary(
      totalEmployees: _employees.length,
      highRiskCount: 1,
      followUpCount: _followUps.length,
      lowRiskCount: 1,
      unreadNotifications: _notifications.where((n) => !n.isRead).length,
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
  Future<List<Employee>> getEmployees({
    String query = '',
    String riskLabel = '',
  }) async {
    final q = query.trim().toLowerCase();
    return _employees.where((e) {
      final matchesQ = q.isEmpty ||
          e.name.toLowerCase().contains(q) ||
          e.id.toLowerCase().contains(q);
      final matchesRisk = riskLabel.isEmpty || e.riskLabel == riskLabel;
      return matchesQ && matchesRisk;
    }).toList();
  }

  @override
  Future<Employee> createEmployee({
    required String employeeCode,
    required String name,
    required String dept,
    required String position,
    required int tenureMonths,
    required int overtimeHours,
    required double satisfactionScore,
    required bool promotionLast2Yrs,
  }) async {
    final emp = Employee(
      id: employeeCode,
      name: name,
      dept: dept,
      position: position,
      tenure: '$tenureMonths bulan',
      tenureMonths: tenureMonths,
      risk: '55%',
      riskLabel: 'Sedang',
      riskScore: 55.0,
      overtimeHours: overtimeHours,
      satisfactionScore: satisfactionScore,
      promotionLast2Yrs: promotionLast2Yrs,
    );
    _employees.add(emp);
    return emp;
  }

  @override
  Future<Employee> updateEmployee({
    required String employeeCode,
    required String name,
    required String dept,
    required String position,
    required int tenureMonths,
    required int overtimeHours,
    required double satisfactionScore,
    required bool promotionLast2Yrs,
  }) async {
    return _employees.firstWhere((e) => e.id == employeeCode);
  }

  @override
  Future<void> deleteEmployee(String employeeCode) async {
    _employees.removeWhere((e) => e.id == employeeCode);
  }

  @override
  Future<List<Employee>> getPredictions() async => _employees;

  @override
  Future<Employee> recalculatePrediction(String employeeCode) async {
    return _employees.firstWhere((e) => e.id == employeeCode);
  }

  @override
  Future<List<FollowUpItem>> getFollowUps({String employeeCode = ''}) async {
    if (employeeCode.isEmpty) return List.of(_followUps);
    return _followUps.where((f) => f.employeeCode == employeeCode).toList();
  }

  @override
  Future<FollowUpItem> createFollowUp({
    required String employeeCode,
    required String actionType,
    required String responsible,
    required String followUpDate,
    required String notes,
  }) async {
    final emp = _employees.firstWhere((e) => e.id == employeeCode);
    final item = FollowUpItem(
      id: _nextFollowUpId++,
      employeeCode: employeeCode,
      employeeName: emp.name,
      actionType: actionType,
      responsible: responsible,
      followUpDate: followUpDate,
      notes: notes,
      status: 'Terjadwal',
    );
    _followUps.insert(0, item);
    return item;
  }

  @override
  Future<FollowUpItem> updateFollowUpStatus({
    required int followUpId,
    required String status,
  }) async {
    final idx = _followUps.indexWhere((f) => f.id == followUpId);
    final old = _followUps[idx];
    final updated = FollowUpItem(
      id: old.id,
      employeeCode: old.employeeCode,
      employeeName: old.employeeName,
      actionType: old.actionType,
      responsible: old.responsible,
      followUpDate: old.followUpDate,
      notes: old.notes,
      status: status,
    );
    _followUps[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteFollowUp(int followUpId) async {
    _followUps.removeWhere((f) => f.id == followUpId);
  }

  @override
  Future<void> registerFcmToken({
    required String userEmail,
    required String fcmToken,
    String platform = 'android',
  }) async {}

  @override
  Future<List<NotificationItem>> getNotifications() async =>
      List.of(_notifications);

  @override
  Future<NotificationItem> sendNotification({
    required String title,
    required String body,
    String category = 'info',
    String? employeeCode,
  }) async {
    final notif = NotificationItem(
      id: _nextNotifId++,
      title: title,
      body: body,
      category: category,
      employeeCode: employeeCode,
    );
    _notifications.insert(0, notif);
    return notif;
  }

  @override
  Future<void> markNotificationRead(int notificationId) async {}

  @override
  Future<ReportSummary> getReportSummary() async {
    return ReportSummary(
      totalEmployees: _employees.length,
      lowRiskCount: 1,
      mediumRiskCount: 1,
      highRiskCount: 1,
      totalFollowUps: _followUps.length,
      pendingFollowUps:
          _followUps.where((f) => f.status != 'Selesai').length,
      completedFollowUps:
          _followUps.where((f) => f.status == 'Selesai').length,
      totalNotifications: _notifications.length,
      firestoreSyncEnabled: true,
    );
  }
}

class FakeAuthService implements HrisAuthService {
  FakeAuthService(this._apiClient);

  final HrisApiClient _apiClient;

  @override
  bool get isFirebaseReady => true;

  @override
  Future<UserSession> signInWithEmail({
    required String identifier,
    required String password,
  }) {
    return _apiClient.login(identifier: identifier, password: password);
  }

  @override
  Future<UserSession> signInWithGoogle() async {
    return const UserSession(
      username: 'google.hr',
      email: 'google.hr@gmail.com',
      fullName: 'Google HR User',
      role: 'Staf HR',
      uid: 'uid-google-123',
      emailVerified: true,
      authProvider: 'google',
    );
  }

  @override
  Future<UserSession> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String role,
  }) async {
    return UserSession(
      username: email.split('@').first,
      email: email,
      fullName: fullName,
      role: role,
      uid: 'uid-reg-123',
      emailVerified: false,
      authProvider: 'firebase_email',
    );
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> resendVerificationEmail() async {}

  @override
  Future<bool> reloadEmailVerifiedStatus() async => true;

  @override
  Future<void> signOut() async {}
}

class FakeNotificationService implements HrisNotificationService {
  @override
  String? get currentToken => 'fake-fcm-token-123';

  @override
  Future<void> initializeForUser({required String email, String? uid}) async {}

  @override
  Future<void> showLocalNotification({
    required String title,
    required String body,
  }) async {}
}

class FakeFirestoreService implements HrisFirestoreService {
  @override
  bool get isAvailable => true;

  @override
  Stream<List<FollowUpItem>> watchFollowUps({String? employeeCode}) =>
      Stream.value(const [
        FollowUpItem(
          id: 1,
          employeeCode: 'EMP-024',
          employeeName: 'Andi Pratama',
          actionType: 'Wawancara retensi',
          responsible: 'Manajer HR',
          followUpDate: '24 November 2026',
          notes: 'Evaluasi jam lembur',
          status: 'Terjadwal',
          source: 'Cloud Firestore',
        ),
      ]);

  @override
  Stream<List<FirestorePredictionRecord>> watchPredictions() =>
      Stream.value(const [
        FirestorePredictionRecord(
          employeeCode: 'EMP-024',
          name: 'Andi Pratama',
          dept: 'Operasional',
          riskScore: 72.0,
          riskLabel: 'Tinggi',
          factors: ['Jam lembur tinggi (34 jam/bulan)'],
        ),
      ]);

  @override
  Stream<List<NotificationItem>> watchNotifications() => Stream.value(const [
        NotificationItem(
          id: 1,
          title: 'Peringatan Risiko Tinggi',
          body: 'Andi Pratama (EMP-024) memiliki estimasi risiko 72%.',
          category: 'high_risk',
          employeeCode: 'EMP-024',
          source: 'Cloud Firestore',
        ),
      ]);

  @override
  Stream<Map<String, dynamic>?> watchUserProfile(String docId) =>
      Stream.value({
        'full_name': 'Staf HR',
        'role': 'Staf HR',
        'last_login_at': '2026-12-11T10:00:00Z',
      });
}

Widget _buildTestApp() {
  final api = FakeHrisApiClient();
  return HRISApp(
    apiClient: api,
    authService: FakeAuthService(api),
    notificationService: FakeNotificationService(),
    firestoreService: FakeFirestoreService(),
  );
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
  testWidgets('Skenario 1 & 2: Login page, Google Sign-In, and Dashboard',
      (WidgetTester tester) async {
    await tester.pumpWidget(_buildTestApp());

    expect(find.text('HRIS MOBILE'), findsOneWidget);
    expect(find.text('MASUK'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.text('Daftar Akun'), findsOneWidget);

    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    expect(find.text('Halo, Staf HR'), findsOneWidget);
    expect(find.text('Distribusi Risiko Turnover'), findsOneWidget);
  });

  testWidgets('Skenario 2b: Forgot password sends reset email feedback',
      (WidgetTester tester) async {
    await tester.pumpWidget(_buildTestApp());

    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();

    expect(find.text('Lupa Kata Sandi'), findsOneWidget);
    await tester.tap(find.text('KIRIM EMAIL RESET KATA SANDI'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tautan reset kata sandi telah dikirim'),
        findsOneWidget);
  });

  testWidgets('Skenario 3: Bottom navigation & Cloud Firestore output on Reports',
      (WidgetTester tester) async {
    await tester.pumpWidget(_buildTestApp());
    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    await _tapNavTab(tester, 'Karyawan');
    expect(find.text('Data Karyawan'), findsOneWidget);

    await _tapNavTab(tester, 'Prediksi');
    expect(find.text('Prediksi Turnover'), findsOneWidget);

    await _tapNavTab(tester, 'Laporan');
    expect(find.text('Laporan HRIS'), findsOneWidget);
    expect(find.text('Output Data Cloud Firestore'), findsOneWidget);
    expect(find.text('Andi Pratama (EMP-024)'), findsOneWidget);

    await _tapNavTab(tester, 'Beranda');
    expect(find.text('Halo, Staf HR'), findsOneWidget);
  });

  testWidgets('Skenario 4 & 5: Employee search and detail risk view',
      (WidgetTester tester) async {
    await tester.pumpWidget(_buildTestApp());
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
    await tester.pumpWidget(_buildTestApp());
    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();

    await _tapNavTab(tester, 'Karyawan');

    await tester.tap(find.text('Andi Pratama'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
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
