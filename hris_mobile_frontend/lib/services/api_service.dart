import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/dashboard_summary.dart';
import '../models/employee.dart';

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

  Future<DashboardSummary> getDashboard();

  Future<List<Employee>> getEmployees({String query = ''});

  Future<List<Employee>> getPredictions();

  Future<Employee> recalculatePrediction(String employeeCode);

  Future<void> createFollowUp({
    required String employeeCode,
    required String actionType,
    required String responsible,
    required String followUpDate,
    required String notes,
  });

  Future<ReportSummary> getReportSummary();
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
  Future<DashboardSummary> getDashboard() async {
    final res = await _client.get(_uri('/api/dashboard'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return DashboardSummary.fromJson(data);
  }

  @override
  Future<List<Employee>> getEmployees({String query = ''}) async {
    final res = await _client.get(
      _uri('/api/employees', query.isEmpty ? null : {'q': query}),
    );
    final data = _decodeResponse(res) as List<dynamic>;
    return data
        .map((item) => Employee.fromJson(item as Map<String, dynamic>))
        .toList();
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
  Future<void> createFollowUp({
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
    _decodeResponse(res);
  }

  @override
  Future<ReportSummary> getReportSummary() async {
    final res = await _client.get(_uri('/api/reports/summary'));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return ReportSummary.fromJson(data);
  }
}
