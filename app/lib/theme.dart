import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// هوية «شغل البلد»: كحلي + برتقالي + ورق
class AppColors {
  static const navy = Color(0xFF1B2440);      // كحلي البلد
  static const orange = Color(0xFFE2603A);    // برتقالي الشغل
  static const ink = Color(0xFF101B33);       // حبر
  static const gray = Color(0xFF657280);      // رمادي
  static const paper = Color(0xFFF4F7ED);     // ورق
  static const card = Color(0xFFFFFFFF);
  static const green = Color(0xFF2E7D5B);
  static const amber = Color(0xFFE9A23B);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      primary: AppColors.navy,
      secondary: AppColors.orange,
      surface: AppColors.card,
    ),
  );
  final t = GoogleFonts.almaraiTextTheme(base.textTheme);
  return base.copyWith(
    textTheme: t.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: GoogleFonts.almarai(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE3E7DC)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE3E7DC)),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
  );
}
