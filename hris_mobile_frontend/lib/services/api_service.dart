import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/dashboard_summary.dart';
import '../models/employee.dart';
import '../models/master_data.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class HrisApiClient {
  Future<UserSession> login({
    required String identifier,
    required String password,
  });

  Future<UserSession> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? firebaseUid,
    bool emailVerified = false,
  });

  Future<UserSession> syncFirebaseUser({
    required String uid,
    required String email,
    required String fullName,
    String role = 'Staf HR',
    bool emailVerified = false,
  });

  Future<DashboardSummary> getDashboard();

  Future<List<Employee>> getEmployees({
    String query = '',
    String dept = '',
    String riskLabel = '',
  });

  Future<Employee> createEmployee({
    required String employeeCode,
    required String name,
    required String dept,
    required String position,
    required int tenureMonths,
    required int overtimeHours,
    required double satisfactionScore,
    required bool promotionLast2Yrs,
  });

  Future<Employee> updateEmployee({
    required String employeeCode,
    required String name,
    required String dept,
    required String position,
    required int tenureMonths,
    required int overtimeHours,
    required double satisfactionScore,
    required bool promotionLast2Yrs,
  });

  Future<void> deleteEmployee(String employeeCode);

  Future<List<Employee>> getPredictions();

  Future<Employee> recalculatePrediction(String employeeCode);

  Future<List<FollowUpItem>> getFollowUps({String employeeCode = ''});

  Future<FollowUpItem> createFollowUp({
    required String employeeCode,
    required String actionType,
    required String responsible,
    required String followUpDate,
    required String notes,
  });

  Future<FollowUpItem> updateFollowUpStatus({
    required int followUpId,
    required String status,
  });

  Future<void> deleteFollowUp(int followUpId);

  Future<void> registerFcmToken({
    required String userEmail,
    required String fcmToken,
    String platform = 'android',
  });

  Future<List<NotificationItem>> getNotifications();

  Future<NotificationItem> sendNotification({
    required String title,
    required String body,
    String category = 'info',
    String? employeeCode,
  });

  Future<void> markNotificationRead(int notificationId);

  Future<void> markAllNotificationsRead();

  Future<void> deleteNotification(int notificationId);

  Future<ReportSummary> getReportSummary();

  Future<bool> checkHealth();

  // Random Forest ML endpoints
  Future<ModelInfo> getModelInfo();

  Future<SimulationResult> simulatePrediction({
    required int tenureMonths,
    required int overtimeHours,
    required double satisfactionScore,
    required bool promotionLast2Yrs,
  });

  Future<BatchRecalculateResult> recalculateAllPredictions();

  Future<List<PredictionHistoryItem>> getPredictionHistory(String employeeCode);

  // Master Data endpoints
  Future<List<DepartmentItem>> getDepartments({bool activeOnly = false});

  Future<DepartmentItem> createDepartment({
    required String code,
    required String name,
    String description = '',
  });

  Future<DepartmentItem> updateDepartment({
    required int id,
    String? code,
    String? name,
    String? description,
    bool? isActive,
  });

  Future<void> deleteDepartment(int id);

  Future<List<PositionItem>> getPositions({
    String departmentName = '',
    bool activeOnly = false,
  });

  Future<PositionItem> createPosition({
    required String name,
    required String departmentName,
    required String level,
  });

  Future<PositionItem> updatePosition({
    required int id,
    String? name,
    String? departmentName,
    String? level,
    bool? isActive,
  });

  Future<void> deletePosition(int id);

  Future<List<ActionTypeItem>> getActionTypes({bool activeOnly = false});

  Future<ActionTypeItem> createActionType({
    required String name,
    String description = '',
    String defaultPriority = 'Sedang',
  });

  Future<ActionTypeItem> updateActionType({
    required int id,
    String? name,
    String? description,
    String? defaultPriority,
    bool? isActive,
  });

  Future<void> deleteActionType(int id);

  // Modul Admin endpoints
  Future<AdminOverview> getAdminOverview();

  Future<List<AdminUserItem>> getAdminUsers();

  Future<AdminUserItem> createAdminUser({
    required String fullName,
    required String email,
    required String password,
    required String role,
  });

  Future<AdminUserItem> updateAdminUser({
    required int id,
    String? fullName,
    String? role,
    bool? emailVerified,
  });

  Future<void> deleteAdminUser(int id);

  Future<ModelSettingItem> getModelSettings();

  Future<ModelSettingItem> updateModelSettings({
    required int nEstimators,
    required int maxDepth,
    required double highRiskThreshold,
    required double mediumRiskThreshold,
    required int overtimeWarningHours,
    required double lowSatisfactionThreshold,
  });
}

class HttpHrisApiClient implements HrisApiClient {
  HttpHrisApiClient({
    String? baseUrl,
    http.Client? httpClient,
  })  : baseUrl = baseUrl ?? _resolveDefaultBaseUrl(),
        _client = httpClient ?? http.Client();

  static String _resolveDefaultBaseUrl() {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (kIsWeb) return 'http://localhost:8000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  final String baseUrl;
  final http.Client _client;

  Uri _uri(String path, [Map<String, String>? queryParameters]) {
    return Uri.parse('$baseUrl$path').replace(queryParameters: queryParameters);
  }

  dynamic _decodeResponse(http.Response response) {
    final body = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    if (body is Map<String, dynamic> && body['detail'] != null) {
      throw ApiException(body['detail'].toString());
    }
    throw ApiException('Gagal terhubung ke server (${response.statusCode}).');
  }

  @override
  Future<UserSession> login({
    required String identifier,
    required String password,
  }) async {
    final res = await _client.post(
      _uri('/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'identifier': identifier,
        'password': password,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return UserSession.fromJson(data);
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
    final res = await _client.post(
      _uri('/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': fullName,
        'email': email,
        'password': password,
        'role': role,
        'firebase_uid': firebaseUid,
        'email_verified': emailVerified,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return UserSession.fromJson(data);
  }

  @override
  Future<UserSession> syncFirebaseUser({
    required String uid,
    required String email,
    required String fullName,
    String role = 'Staf HR',
    bool emailVerified = false,
  }) async {
    final res = await _client.post(
      _uri('/api/auth/firebase-sync'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'uid': uid,
        'email': email,
        'full_name': fullName,
        'role': role,
        'email_verified': emailVerified,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return UserSession.fromJson(data);
  }

  @override
  Future<DashboardSummary> getDashboard() async {
    final res = await _client.get(_uri('/api/dashboard'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return DashboardSummary.fromJson(data);
  }

  @override
  Future<List<Employee>> getEmployees({
    String query = '',
    String dept = '',
    String riskLabel = '',
  }) async {
    final params = <String, String>{};
    if (query.isNotEmpty) params['q'] = query;
    if (dept.isNotEmpty) params['dept'] = dept;
    if (riskLabel.isNotEmpty) params['risk_label'] = riskLabel;
    final res = await _client.get(
      _uri('/api/employees', params.isEmpty ? null : params),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => Employee.fromJson(item as Map<String, dynamic>))
        .toList();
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
    final res = await _client.post(
      _uri('/api/employees'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'employee_code': employeeCode,
        'name': name,
        'dept': dept,
        'position': position,
        'tenure_months': tenureMonths,
        'overtime_hours': overtimeHours,
        'satisfaction_score': satisfactionScore,
        'promotion_last_2yrs': promotionLast2Yrs,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return Employee.fromJson(data);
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
    final res = await _client.put(
      _uri('/api/employees/$employeeCode'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'dept': dept,
        'position': position,
        'tenure_months': tenureMonths,
        'overtime_hours': overtimeHours,
        'satisfaction_score': satisfactionScore,
        'promotion_last_2yrs': promotionLast2Yrs,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return Employee.fromJson(data);
  }

  @override
  Future<void> deleteEmployee(String employeeCode) async {
    final res = await _client.delete(_uri('/api/employees/$employeeCode'));
    _decodeResponse(res);
  }

  @override
  Future<List<Employee>> getPredictions() async {
    final res = await _client.get(_uri('/api/predictions'));
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => Employee.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Employee> recalculatePrediction(String employeeCode) async {
    final res = await _client.post(
      _uri('/api/predictions/$employeeCode/recalculate'),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return Employee.fromJson(data);
  }

  @override
  Future<List<FollowUpItem>> getFollowUps({String employeeCode = ''}) async {
    final res = await _client.get(
      _uri(
        '/api/follow-ups',
        employeeCode.isEmpty ? null : {'employee_code': employeeCode},
      ),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => FollowUpItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<FollowUpItem> createFollowUp({
    required String employeeCode,
    required String actionType,
    required String responsible,
    required String followUpDate,
    required String notes,
  }) async {
    final res = await _client.post(
      _uri('/api/follow-ups'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'employee_code': employeeCode,
        'action_type': actionType,
        'responsible': responsible,
        'follow_up_date': followUpDate,
        'notes': notes,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return FollowUpItem.fromJson(data);
  }

  @override
  Future<FollowUpItem> updateFollowUpStatus({
    required int followUpId,
    required String status,
  }) async {
    final res = await _client.patch(
      _uri('/api/follow-ups/$followUpId/status'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'status': status}),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return FollowUpItem.fromJson(data);
  }

  @override
  Future<void> deleteFollowUp(int followUpId) async {
    final res = await _client.delete(_uri('/api/follow-ups/$followUpId'));
    _decodeResponse(res);
  }

  @override
  Future<void> registerFcmToken({
    required String userEmail,
    required String fcmToken,
    String platform = 'android',
  }) async {
    final res = await _client.post(
      _uri('/api/notifications/register-token'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_email': userEmail,
        'fcm_token': fcmToken,
        'platform': platform,
      }),
    );
    _decodeResponse(res);
  }

  @override
  Future<List<NotificationItem>> getNotifications() async {
    final res = await _client.get(_uri('/api/notifications'));
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => NotificationItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<NotificationItem> sendNotification({
    required String title,
    required String body,
    String category = 'info',
    String? employeeCode,
  }) async {
    final res = await _client.post(
      _uri('/api/notifications/send'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': title,
        'body': body,
        'category': category,
        'employee_code': employeeCode,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return NotificationItem.fromJson(data);
  }

  @override
  Future<void> markNotificationRead(int notificationId) async {
    final res = await _client.patch(
      _uri('/api/notifications/$notificationId/read'),
    );
    _decodeResponse(res);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    final res = await _client.patch(_uri('/api/notifications/read-all'));
    _decodeResponse(res);
  }

  @override
  Future<void> deleteNotification(int notificationId) async {
    final res = await _client.delete(_uri('/api/notifications/$notificationId'));
    _decodeResponse(res);
  }

  @override
  Future<ReportSummary> getReportSummary() async {
    final res = await _client.get(_uri('/api/reports/summary'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ReportSummary.fromJson(data);
  }

  @override
  Future<bool> checkHealth() async {
    try {
      final res = await _client
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ModelInfo> getModelInfo() async {
    final res = await _client.get(_uri('/api/predictions/model-info'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ModelInfo.fromJson(data);
  }

  @override
  Future<SimulationResult> simulatePrediction({
    required int tenureMonths,
    required int overtimeHours,
    required double satisfactionScore,
    required bool promotionLast2Yrs,
  }) async {
    final res = await _client.post(
      _uri('/api/predictions/simulate'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'tenure_months': tenureMonths,
        'overtime_hours': overtimeHours,
        'satisfaction_score': satisfactionScore,
        'promotion_last_2yrs': promotionLast2Yrs,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return SimulationResult.fromJson(data);
  }

  @override
  Future<BatchRecalculateResult> recalculateAllPredictions() async {
    final res = await _client.post(_uri('/api/predictions/recalculate-all'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return BatchRecalculateResult.fromJson(data);
  }

  @override
  Future<List<PredictionHistoryItem>> getPredictionHistory(
    String employeeCode,
  ) async {
    final res = await _client.get(
      _uri('/api/predictions/$employeeCode/history'),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map(
          (item) => PredictionHistoryItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<List<DepartmentItem>> getDepartments({bool activeOnly = false}) async {
    final res = await _client.get(
      _uri(
        '/api/master/departments',
        activeOnly ? {'active_only': 'true'} : null,
      ),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => DepartmentItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<DepartmentItem> createDepartment({
    required String code,
    required String name,
    String description = '',
  }) async {
    final res = await _client.post(
      _uri('/api/master/departments'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'code': code,
        'name': name,
        'description': description,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return DepartmentItem.fromJson(data);
  }

  @override
  Future<DepartmentItem> updateDepartment({
    required int id,
    String? code,
    String? name,
    String? description,
    bool? isActive,
  }) async {
    final payload = <String, dynamic>{};
    if (code != null) payload['code'] = code;
    if (name != null) payload['name'] = name;
    if (description != null) payload['description'] = description;
    if (isActive != null) payload['is_active'] = isActive;
    final res = await _client.put(
      _uri('/api/master/departments/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return DepartmentItem.fromJson(data);
  }

  @override
  Future<void> deleteDepartment(int id) async {
    final res = await _client.delete(_uri('/api/master/departments/$id'));
    _decodeResponse(res);
  }

  @override
  Future<List<PositionItem>> getPositions({
    String departmentName = '',
    bool activeOnly = false,
  }) async {
    final params = <String, String>{};
    if (departmentName.isNotEmpty) params['department_name'] = departmentName;
    if (activeOnly) params['active_only'] = 'true';
    final res = await _client.get(
      _uri('/api/master/positions', params.isEmpty ? null : params),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => PositionItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<PositionItem> createPosition({
    required String name,
    required String departmentName,
    required String level,
  }) async {
    final res = await _client.post(
      _uri('/api/master/positions'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'department_name': departmentName,
        'level': level,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return PositionItem.fromJson(data);
  }

  @override
  Future<PositionItem> updatePosition({
    required int id,
    String? name,
    String? departmentName,
    String? level,
    bool? isActive,
  }) async {
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name;
    if (departmentName != null) payload['department_name'] = departmentName;
    if (level != null) payload['level'] = level;
    if (isActive != null) payload['is_active'] = isActive;
    final res = await _client.put(
      _uri('/api/master/positions/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return PositionItem.fromJson(data);
  }

  @override
  Future<void> deletePosition(int id) async {
    final res = await _client.delete(_uri('/api/master/positions/$id'));
    _decodeResponse(res);
  }

  @override
  Future<List<ActionTypeItem>> getActionTypes({bool activeOnly = false}) async {
    final res = await _client.get(
      _uri(
        '/api/master/action-types',
        activeOnly ? {'active_only': 'true'} : null,
      ),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => ActionTypeItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ActionTypeItem> createActionType({
    required String name,
    String description = '',
    String defaultPriority = 'Sedang',
  }) async {
    final res = await _client.post(
      _uri('/api/master/action-types'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'description': description,
        'default_priority': defaultPriority,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ActionTypeItem.fromJson(data);
  }

  @override
  Future<ActionTypeItem> updateActionType({
    required int id,
    String? name,
    String? description,
    String? defaultPriority,
    bool? isActive,
  }) async {
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name;
    if (description != null) payload['description'] = description;
    if (defaultPriority != null) payload['default_priority'] = defaultPriority;
    if (isActive != null) payload['is_active'] = isActive;
    final res = await _client.put(
      _uri('/api/master/action-types/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ActionTypeItem.fromJson(data);
  }

  @override
  Future<void> deleteActionType(int id) async {
    final res = await _client.delete(_uri('/api/master/action-types/$id'));
    _decodeResponse(res);
  }

  @override
  Future<AdminOverview> getAdminOverview() async {
    final res = await _client.get(_uri('/api/admin/overview'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return AdminOverview.fromJson(data);
  }

  @override
  Future<List<AdminUserItem>> getAdminUsers() async {
    final res = await _client.get(_uri('/api/admin/users'));
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => AdminUserItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<AdminUserItem> createAdminUser({
    required String fullName,
    required String email,
    required String password,
    required String role,
  }) async {
    final res = await _client.post(
      _uri('/api/admin/users'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': fullName,
        'email': email,
        'password': password,
        'role': role,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return AdminUserItem.fromJson(data);
  }

  @override
  Future<AdminUserItem> updateAdminUser({
    required int id,
    String? fullName,
    String? role,
    bool? emailVerified,
  }) async {
    final payload = <String, dynamic>{};
    if (fullName != null) payload['full_name'] = fullName;
    if (role != null) payload['role'] = role;
    if (emailVerified != null) payload['email_verified'] = emailVerified;
    final res = await _client.put(
      _uri('/api/admin/users/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return AdminUserItem.fromJson(data);
  }

  @override
  Future<void> deleteAdminUser(int id) async {
    final res = await _client.delete(_uri('/api/admin/users/$id'));
    _decodeResponse(res);
  }

  @override
  Future<ModelSettingItem> getModelSettings() async {
    final res = await _client.get(_uri('/api/admin/model-settings'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ModelSettingItem.fromJson(data);
  }

  @override
  Future<ModelSettingItem> updateModelSettings({
    required int nEstimators,
    required int maxDepth,
    required double highRiskThreshold,
    required double mediumRiskThreshold,
    required int overtimeWarningHours,
    required double lowSatisfactionThreshold,
  }) async {
    final res = await _client.put(
      _uri('/api/admin/model-settings'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'n_estimators': nEstimators,
        'max_depth': maxDepth,
        'high_risk_threshold': highRiskThreshold,
        'medium_risk_threshold': mediumRiskThreshold,
        'overtime_warning_hours': overtimeWarningHours,
        'low_satisfaction_threshold': lowSatisfactionThreshold,
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ModelSettingItem.fromJson(data);
  }
}
