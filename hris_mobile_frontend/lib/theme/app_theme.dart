import 'package:flutter/material.dart';

/// Palet warna dan tema Material 3 untuk aplikasi HRIS Mobile.
class AppColors {
  AppColors._();

  static const Color navy = Color(0xFF173A72);
  static const Color blue = Color(0xFF2563EB);
  static const Color background = Color(0xFFF5F7FB);
  static const Color green = Color(0xFF16A34A);
  static const Color orange = Color(0xFFF59E0B);
  static const Color red = Color(0xFFDC2626);

  /// Mengembalikan warna status berdasarkan kategori risiko turnover.
  static Color forRiskLabel(String riskLabel) {
    switch (riskLabel) {
      case 'Tinggi':
        return red;
      case 'Sedang':
        return orange;
      default:
        return green;
    }
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue),
        scaffoldBackgroundColor: AppColors.background,
        fontFamily: 'Roboto',
      );
}
