import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Primary orange palette ──────────────────────────────────────────────
  static const Color primary     = Color(0xFFFF9800); // Orange #FF9800
  static const Color primaryDark = Color(0xFFF57C00); // Orange dark
  static const Color primaryLight = Color(0xFFFFE0B2); // Orange فاتح جداً (خلفيات)
  static const Color primaryLight2 = Color(0xFFFCBE31);
  static const Color background = Color(0xFFF5F5F0);
  static const Color cardBg     = Color(0xFFFFFFFF);
  static const Color darkBg     = Color(0xFF1A1A2E);
  static const Color textDark   = Color(0xFF1A1A2E);
  static const Color textGrey   = Color(0xFF9E9E9E);
  static const Color textLight  = Color(0xFFBDBDBD);
  static const Color success    = Color(0xFF4CAF50);
  static const Color error      = Color(0xFFF44336);
  static const Color emergency  = Color(0xFFFF5722);
  static const Color periodic   = Color(0xFFFF9800);

  static ThemeData get theme => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: primary),
    useMaterial3: true,
    scaffoldBackgroundColor: background,
    textTheme: GoogleFonts.interTextTheme(),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      elevation: 0,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: textDark,
      ),
      iconTheme: const IconThemeData(color: textDark),
    ),
  );
}