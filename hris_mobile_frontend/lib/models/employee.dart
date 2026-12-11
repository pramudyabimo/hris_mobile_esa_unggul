/// Model data karyawan beserta estimasi risiko turnover dari backend Random Forest.
class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.dept,
    required this.position,
    required this.tenure,
    required this.risk,
    required this.riskLabel,
    this.tenureMonths = 24,
    this.riskScore = 0,
    this.overtimeHours = 10,
    this.satisfactionScore = 3.5,
    this.promotionLast2Yrs = false,
    this.factors = const [
      'Riwayat masa kerja dan jabatan',
      'Data dan indikator kepegawaian',
      'Konteks hasil perlu dikonfirmasi oleh HR',
    ],
  });

  factory Employee.fromJson(Map<String, dynamic> json) {
    final rawFactors = json['factors'] as List<dynamic>? ?? const [];
    return Employee(
      id: json['id'] as String,
      name: json['name'] as String,
      dept: json['dept'] as String,
      position: json['position'] as String,
      tenure: json['tenure'] as String,
      tenureMonths: (json['tenure_months'] as num?)?.toInt() ?? 24,
      risk: json['risk'] as String,
      riskLabel: json['risk_label'] as String,
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0,
      overtimeHours: (json['overtime_hours'] as num?)?.toInt() ?? 10,
      satisfactionScore: (json['satisfaction_score'] as num?)?.toDouble() ?? 3.5,
      promotionLast2Yrs: json['promotion_last_2yrs'] as bool? ?? false,
      factors: rawFactors.map((e) => e.toString()).toList(),
    );
  }

  final String id;
  final String name;
  final String dept;
  final String position;
  final String tenure;
  final int tenureMonths;
  final String risk;
  final String riskLabel;
  final double riskScore;
  final int overtimeHours;
  final double satisfactionScore;
  final bool promotionLast2Yrs;
  final List<String> factors;

  /// Mengambil maksimal dua huruf inisial dari nama karyawan.
  String get initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .map((part) => part[0].toUpperCase())
      .take(2)
      .join();
}
