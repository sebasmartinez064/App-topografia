import 'package:flutter/material.dart';

class AppTheme {
  static const Color primaryBlue = Color(0xFF1E40AF);
  static const Color lightBlue = Color(0xFF3B82F6);
  static const Color accentGreen = Color(0xFF16A34A);
  static const Color accentOrange = Color(0xFFD97706);
  static const Color accentRed = Color(0xFFDC2626);
  static const Color bgGray = Color(0xFFF8FAFC);
  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF64748B);

  static final Map<String, Color> categoryColors = {
    'Vía': const Color(0xFF2563EB),
    'Alcantarilla': const Color(0xFF7C3AED),
    'Puente': const Color(0xFFD97706),
    'Drenaje': const Color(0xFF0891B2),
    'Señalización': const Color(0xFF16A34A),
    'Obras de contención': const Color(0xFFDC2626),
    'Movimiento de tierras': const Color(0xFF92400E),
  };

  static Color getCategoryColor(String category) =>
      categoryColors[category] ?? const Color(0xFF6B7280);

  static final Map<String, Color> statusColors = {
    'pendiente': const Color(0xFF6B7280),
    'en_progreso': const Color(0xFF2563EB),
    'completado': const Color(0xFF16A34A),
    'revisado': const Color(0xFF7C3AED),
  };

  static Color getStatusColor(String status) =>
      statusColors[status] ?? const Color(0xFF6B7280);

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryBlue,
          primary: primaryBlue,
          secondary: lightBlue,
          surface: bgGray,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          color: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: primaryBlue, width: 2),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding:
                const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
        ),
        navigationRailTheme: const NavigationRailThemeData(
          backgroundColor: Color(0xFF1E293B),
          selectedIconTheme: IconThemeData(color: Colors.white),
          unselectedIconTheme: IconThemeData(color: Color(0xFF94A3B8)),
          selectedLabelTextStyle: TextStyle(color: Colors.white),
          unselectedLabelTextStyle: TextStyle(color: Color(0xFF94A3B8)),
          indicatorColor: Color(0xFF2563EB),
        ),
      );
}
