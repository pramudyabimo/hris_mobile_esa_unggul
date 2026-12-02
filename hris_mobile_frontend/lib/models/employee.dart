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
    this.riskScore = 0,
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
      risk: json['risk'] as String,
      riskLabel: json['risk_label'] as String,
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0,
      factors: rawFactors.map((e) => e.toString()).toList(),
    );
  }

  final String id;
  final String name;
  final String dept;
  final String position;
  final String tenure;
  final String risk;
  final String riskLabel;
  final double riskScore;
  final List<String> factors;

  /// Mengambil maksimal dua huruf inisial dari nama karyawan.
  String get initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .map((part) => part[0])
      .take(2)
      .join();
}
