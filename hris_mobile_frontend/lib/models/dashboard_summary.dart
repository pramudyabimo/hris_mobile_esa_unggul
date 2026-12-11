class UserSession {
  const UserSession({
    required this.username,
    required this.email,
    required this.fullName,
    required this.role,
    this.uid,
    this.emailVerified = true,
    this.authProvider = 'email',
  });

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      username: json['username'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      role: json['role'] as String,
      uid: json['uid'] as String?,
      emailVerified: json['email_verified'] as bool? ?? true,
      authProvider: json['auth_provider'] as String? ?? 'email',
    );
  }

  UserSession copyWith({
    String? username,
    String? email,
    String? fullName,
    String? role,
    String? uid,
    bool? emailVerified,
    String? authProvider,
  }) {
    return UserSession(
      username: username ?? this.username,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      uid: uid ?? this.uid,
      emailVerified: emailVerified ?? this.emailVerified,
      authProvider: authProvider ?? this.authProvider,
    );
  }

  final String username;
  final String email;
  final String fullName;
  final String role;
  final String? uid;
  final bool emailVerified;
  final String authProvider;

  String get initials => fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .map((part) => part[0].toUpperCase())
      .take(2)
      .join();
}

class RiskDistribution {
  const RiskDistribution({
    required this.lowCount,
    required this.mediumCount,
    required this.highCount,
    required this.lowPercent,
    required this.mediumPercent,
    required this.highPercent,
  });

  factory RiskDistribution.fromJson(Map<String, dynamic> json) {
    return RiskDistribution(
      lowCount: json['low_count'] as int,
      mediumCount: json['medium_count'] as int,
      highCount: json['high_count'] as int,
      lowPercent: (json['low_percent'] as num).toDouble(),
      mediumPercent: (json['medium_percent'] as num).toDouble(),
      highPercent: (json['high_percent'] as num).toDouble(),
    );
  }

  final int lowCount;
  final int mediumCount;
  final int highCount;
  final double lowPercent;
  final double mediumPercent;
  final double highPercent;
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalEmployees,
    required this.highRiskCount,
    required this.followUpCount,
    required this.lowRiskCount,
    required this.distribution,
    this.unreadNotifications = 0,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      totalEmployees: json['total_employees'] as int,
      highRiskCount: json['high_risk_count'] as int,
      followUpCount: json['follow_up_count'] as int,
      lowRiskCount: json['low_risk_count'] as int,
      unreadNotifications: (json['unread_notifications'] as num?)?.toInt() ?? 0,
      distribution: RiskDistribution.fromJson(
        json['distribution'] as Map<String, dynamic>,
      ),
    );
  }

  final int totalEmployees;
  final int highRiskCount;
  final int followUpCount;
  final int lowRiskCount;
  final int unreadNotifications;
  final RiskDistribution distribution;
}

class ReportSummary {
  const ReportSummary({
    required this.totalEmployees,
    required this.lowRiskCount,
    required this.mediumRiskCount,
    required this.highRiskCount,
    required this.totalFollowUps,
    required this.pendingFollowUps,
    required this.firestoreSyncEnabled,
    this.completedFollowUps = 0,
    this.totalNotifications = 0,
  });

  factory ReportSummary.fromJson(Map<String, dynamic> json) {
    return ReportSummary(
      totalEmployees: json['total_employees'] as int,
      lowRiskCount: json['low_risk_count'] as int,
      mediumRiskCount: json['medium_risk_count'] as int,
      highRiskCount: json['high_risk_count'] as int,
      totalFollowUps: json['total_follow_ups'] as int,
      pendingFollowUps: json['pending_follow_ups'] as int,
      completedFollowUps: (json['completed_follow_ups'] as num?)?.toInt() ?? 0,
      totalNotifications: (json['total_notifications'] as num?)?.toInt() ?? 0,
      firestoreSyncEnabled: json['firestore_sync_enabled'] as bool? ?? false,
    );
  }

  final int totalEmployees;
  final int lowRiskCount;
  final int mediumRiskCount;
  final int highRiskCount;
  final int totalFollowUps;
  final int pendingFollowUps;
  final int completedFollowUps;
  final int totalNotifications;
  final bool firestoreSyncEnabled;
}

class FollowUpItem {
  const FollowUpItem({
    required this.id,
    required this.employeeCode,
    required this.employeeName,
    required this.actionType,
    required this.responsible,
    required this.followUpDate,
    required this.notes,
    required this.status,
    this.source = 'PostgreSQL',
  });

  factory FollowUpItem.fromJson(
    Map<String, dynamic> json, {
    String source = 'PostgreSQL',
  }) {
    return FollowUpItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      employeeCode: json['employee_code'] as String? ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      actionType: json['action_type'] as String? ?? '',
      responsible: json['responsible'] as String? ?? '',
      followUpDate: json['follow_up_date'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      status: json['status'] as String? ?? 'Terjadwal',
      source: source,
    );
  }

  final int id;
  final String employeeCode;
  final String employeeName;
  final String actionType;
  final String responsible;
  final String followUpDate;
  final String notes;
  final String status;
  final String source;
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    this.employeeCode,
    this.isRead = false,
    this.createdAt,
    this.source = 'PostgreSQL',
  });

  factory NotificationItem.fromJson(
    Map<String, dynamic> json, {
    String source = 'PostgreSQL',
  }) {
    return NotificationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      category: json['category'] as String? ?? 'info',
      employeeCode: json['employee_code'] as String?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at']?.toString(),
      source: source,
    );
  }

  final int id;
  final String title;
  final String body;
  final String category;
  final String? employeeCode;
  final bool isRead;
  final String? createdAt;
  final String source;
}

class FirestorePredictionRecord {
  const FirestorePredictionRecord({
    required this.employeeCode,
    required this.name,
    required this.dept,
    required this.riskScore,
    required this.riskLabel,
    this.factors = const [],
    this.syncedAt,
  });

  factory FirestorePredictionRecord.fromMap(Map<String, dynamic> data) {
    final rawFactors = data['factors'] as List<dynamic>? ?? const [];
    return FirestorePredictionRecord(
      employeeCode: data['employee_code'] as String? ?? '',
      name: data['name'] as String? ?? '',
      dept: data['dept'] as String? ?? '-',
      riskScore: (data['risk_score'] as num?)?.toDouble() ?? 0,
      riskLabel: data['risk_label'] as String? ?? 'Rendah',
      factors: rawFactors.map((e) => e.toString()).toList(),
      syncedAt: data['synced_at']?.toString(),
    );
  }

  final String employeeCode;
  final String name;
  final String dept;
  final double riskScore;
  final String riskLabel;
  final List<String> factors;
  final String? syncedAt;
}
