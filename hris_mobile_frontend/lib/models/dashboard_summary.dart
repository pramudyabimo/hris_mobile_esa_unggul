class UserSession {
  const UserSession({
    required this.username,
    required this.email,
    required this.fullName,
    required this.role,
  });

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      username: json['username'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      role: json['role'] as String,
    );
  }

  final String username;
  final String email;
  final String fullName;
  final String role;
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
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      totalEmployees: json['total_employees'] as int,
      highRiskCount: json['high_risk_count'] as int,
      followUpCount: json['follow_up_count'] as int,
      lowRiskCount: json['low_risk_count'] as int,
      distribution: RiskDistribution.fromJson(
        json['distribution'] as Map<String, dynamic>,
      ),
    );
  }

  final int totalEmployees;
  final int highRiskCount;
  final int followUpCount;
  final int lowRiskCount;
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
  });

  factory ReportSummary.fromJson(Map<String, dynamic> json) {
    return ReportSummary(
      totalEmployees: json['total_employees'] as int,
      lowRiskCount: json['low_risk_count'] as int,
      mediumRiskCount: json['medium_risk_count'] as int,
      highRiskCount: json['high_risk_count'] as int,
      totalFollowUps: json['total_follow_ups'] as int,
      pendingFollowUps: json['pending_follow_ups'] as int,
      firestoreSyncEnabled: json['firestore_sync_enabled'] as bool? ?? false,
    );
  }

  final int totalEmployees;
  final int lowRiskCount;
  final int mediumRiskCount;
  final int highRiskCount;
  final int totalFollowUps;
  final int pendingFollowUps;
  final bool firestoreSyncEnabled;
}
