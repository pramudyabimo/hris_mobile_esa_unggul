class DepartmentItem {
  const DepartmentItem({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.isActive = true,
    this.employeeCount = 0,
  });

  final int id;
  final String code;
  final String name;
  final String description;
  final bool isActive;
  final int employeeCount;

  factory DepartmentItem.fromJson(Map<String, dynamic> json) {
    return DepartmentItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      employeeCount: (json['employee_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class PositionItem {
  const PositionItem({
    required this.id,
    required this.name,
    required this.departmentName,
    this.level = 'Staff',
    this.isActive = true,
  });

  final int id;
  final String name;
  final String departmentName;
  final String level;
  final bool isActive;

  factory PositionItem.fromJson(Map<String, dynamic> json) {
    return PositionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      departmentName: json['department_name'] as String? ?? '',
      level: json['level'] as String? ?? 'Staff',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class ActionTypeItem {
  const ActionTypeItem({
    required this.id,
    required this.name,
    this.description = '',
    this.defaultPriority = 'Sedang',
    this.isActive = true,
  });

  final int id;
  final String name;
  final String description;
  final String defaultPriority;
  final bool isActive;

  factory ActionTypeItem.fromJson(Map<String, dynamic> json) {
    return ActionTypeItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      defaultPriority: json['default_priority'] as String? ?? 'Sedang',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class AdminUserItem {
  const AdminUserItem({
    required this.id,
    required this.username,
    required this.email,
    required this.fullName,
    required this.role,
    this.emailVerified = true,
  });

  final int id;
  final String username;
  final String email;
  final String fullName;
  final String role;
  final bool emailVerified;

  factory AdminUserItem.fromJson(Map<String, dynamic> json) {
    return AdminUserItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      role: json['role'] as String? ?? 'Staf HR',
      emailVerified: json['email_verified'] as bool? ?? true,
    );
  }
}

class ModelSettingItem {
  const ModelSettingItem({
    required this.nEstimators,
    required this.maxDepth,
    required this.highRiskThreshold,
    required this.mediumRiskThreshold,
    required this.overtimeWarningHours,
    required this.lowSatisfactionThreshold,
    this.updatedAt = '',
  });

  final int nEstimators;
  final int maxDepth;
  final double highRiskThreshold;
  final double mediumRiskThreshold;
  final int overtimeWarningHours;
  final double lowSatisfactionThreshold;
  final String updatedAt;

  factory ModelSettingItem.fromJson(Map<String, dynamic> json) {
    return ModelSettingItem(
      nEstimators: (json['n_estimators'] as num?)?.toInt() ?? 100,
      maxDepth: (json['max_depth'] as num?)?.toInt() ?? 6,
      highRiskThreshold:
          (json['high_risk_threshold'] as num?)?.toDouble() ?? 60.0,
      mediumRiskThreshold:
          (json['medium_risk_threshold'] as num?)?.toDouble() ?? 35.0,
      overtimeWarningHours:
          (json['overtime_warning_hours'] as num?)?.toInt() ?? 20,
      lowSatisfactionThreshold:
          (json['low_satisfaction_threshold'] as num?)?.toDouble() ?? 3.0,
      updatedAt: json['updated_at']?.toString() ?? '',
    );
  }
}

class FeatureImportanceItem {
  const FeatureImportanceItem({
    required this.feature,
    required this.importance,
  });

  final String feature;
  final double importance;

  factory FeatureImportanceItem.fromJson(Map<String, dynamic> json) {
    return FeatureImportanceItem(
      feature: json['feature'] as String? ?? '',
      importance: (json['importance'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ModelInfo {
  const ModelInfo({
    required this.algorithm,
    required this.accuracy,
    required this.precision,
    required this.recall,
    required this.f1Score,
    required this.trainSamples,
    required this.testSamples,
    required this.nEstimators,
    required this.maxDepth,
    required this.highRiskThreshold,
    required this.mediumRiskThreshold,
    required this.overtimeWarningHours,
    required this.lowSatisfactionThreshold,
    required this.featureImportances,
  });

  final String algorithm;
  final double accuracy;
  final double precision;
  final double recall;
  final double f1Score;
  final int trainSamples;
  final int testSamples;
  final int nEstimators;
  final int maxDepth;
  final double highRiskThreshold;
  final double mediumRiskThreshold;
  final int overtimeWarningHours;
  final double lowSatisfactionThreshold;
  final List<FeatureImportanceItem> featureImportances;

  factory ModelInfo.fromJson(Map<String, dynamic> json) {
    return ModelInfo(
      algorithm: json['algorithm'] as String? ?? 'Random Forest Classifier',
      accuracy: (json['accuracy'] as num?)?.toDouble() ?? 0.0,
      precision: (json['precision'] as num?)?.toDouble() ?? 0.0,
      recall: (json['recall'] as num?)?.toDouble() ?? 0.0,
      f1Score: (json['f1_score'] as num?)?.toDouble() ?? 0.0,
      trainSamples: (json['train_samples'] as num?)?.toInt() ?? 0,
      testSamples: (json['test_samples'] as num?)?.toInt() ?? 0,
      nEstimators: (json['n_estimators'] as num?)?.toInt() ?? 100,
      maxDepth: (json['max_depth'] as num?)?.toInt() ?? 6,
      highRiskThreshold:
          (json['high_risk_threshold'] as num?)?.toDouble() ?? 60.0,
      mediumRiskThreshold:
          (json['medium_risk_threshold'] as num?)?.toDouble() ?? 35.0,
      overtimeWarningHours:
          (json['overtime_warning_hours'] as num?)?.toInt() ?? 20,
      lowSatisfactionThreshold:
          (json['low_satisfaction_threshold'] as num?)?.toDouble() ?? 3.0,
      featureImportances: (json['feature_importances'] as List<dynamic>? ?? [])
          .map((e) => FeatureImportanceItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SimulationResult {
  const SimulationResult({
    required this.riskScore,
    required this.riskLabel,
    required this.factors,
    required this.recommendation,
    required this.highRiskThreshold,
    required this.mediumRiskThreshold,
  });

  final double riskScore;
  final String riskLabel;
  final List<String> factors;
  final String recommendation;
  final double highRiskThreshold;
  final double mediumRiskThreshold;

  factory SimulationResult.fromJson(Map<String, dynamic> json) {
    return SimulationResult(
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0.0,
      riskLabel: json['risk_label'] as String? ?? 'Rendah',
      factors: (json['factors'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      recommendation: json['recommendation'] as String? ?? '',
      highRiskThreshold:
          (json['high_risk_threshold'] as num?)?.toDouble() ?? 60.0,
      mediumRiskThreshold:
          (json['medium_risk_threshold'] as num?)?.toDouble() ?? 35.0,
    );
  }
}

class PredictionHistoryItem {
  const PredictionHistoryItem({
    required this.id,
    required this.employeeCode,
    required this.riskScore,
    required this.riskLabel,
    required this.factors,
    required this.predictedAt,
  });

  final int id;
  final String employeeCode;
  final double riskScore;
  final String riskLabel;
  final List<String> factors;
  final String predictedAt;

  factory PredictionHistoryItem.fromJson(Map<String, dynamic> json) {
    return PredictionHistoryItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      employeeCode: json['employee_code'] as String? ?? '',
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0.0,
      riskLabel: json['risk_label'] as String? ?? 'Rendah',
      factors: (json['factors'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      predictedAt: json['predicted_at']?.toString() ?? '',
    );
  }
}

class BatchRecalculateResult {
  const BatchRecalculateResult({
    required this.recalculatedCount,
    required this.highRiskCount,
    required this.mediumRiskCount,
    required this.lowRiskCount,
    required this.message,
  });

  final int recalculatedCount;
  final int highRiskCount;
  final int mediumRiskCount;
  final int lowRiskCount;
  final String message;

  factory BatchRecalculateResult.fromJson(Map<String, dynamic> json) {
    return BatchRecalculateResult(
      recalculatedCount: (json['recalculated_count'] as num?)?.toInt() ?? 0,
      highRiskCount: (json['high_risk_count'] as num?)?.toInt() ?? 0,
      mediumRiskCount: (json['medium_risk_count'] as num?)?.toInt() ?? 0,
      lowRiskCount: (json['low_risk_count'] as num?)?.toInt() ?? 0,
      message: json['message'] as String? ?? '',
    );
  }
}

class AdminOverview {
  const AdminOverview({
    required this.departmentsCount,
    required this.positionsCount,
    required this.actionTypesCount,
    required this.usersCount,
    required this.employeesCount,
    required this.followUpsCount,
    required this.predictionsCount,
    required this.notificationsCount,
    required this.modelAccuracy,
    required this.firestoreSyncEnabled,
  });

  final int departmentsCount;
  final int positionsCount;
  final int actionTypesCount;
  final int usersCount;
  final int employeesCount;
  final int followUpsCount;
  final int predictionsCount;
  final int notificationsCount;
  final double modelAccuracy;
  final bool firestoreSyncEnabled;

  factory AdminOverview.fromJson(Map<String, dynamic> json) {
    return AdminOverview(
      departmentsCount: (json['departments_count'] as num?)?.toInt() ?? 0,
      positionsCount: (json['positions_count'] as num?)?.toInt() ?? 0,
      actionTypesCount: (json['action_types_count'] as num?)?.toInt() ?? 0,
      usersCount: (json['users_count'] as num?)?.toInt() ?? 0,
      employeesCount: (json['employees_count'] as num?)?.toInt() ?? 0,
      followUpsCount: (json['follow_ups_count'] as num?)?.toInt() ?? 0,
      predictionsCount: (json['predictions_count'] as num?)?.toInt() ?? 0,
      notificationsCount: (json['notifications_count'] as num?)?.toInt() ?? 0,
      modelAccuracy: (json['model_accuracy'] as num?)?.toDouble() ?? 0.0,
      firestoreSyncEnabled: json['firestore_sync_enabled'] as bool? ?? false,
    );
  }
}
