import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Brand Colors (matching the image: blue primary, orange accent) ──────
  static const Color primary       = Color(0xFF1565C0); // Deep blue
  static const Color primaryLight  = Color(0xFF1976D2); // Medium blue
  static const Color primaryDark   = Color(0xFF0D47A1); // Dark blue
  static const Color accent        = Color(0xFFFF8C00); // Orange accent
  static const Color accentLight   = Color(0xFF1976D2); // Light orange

  static const Color background    = Color(0xFFF0F4F8);
  static const Color cardBg        = Color(0xFFFFFFFF);
  static const Color darkBg        = Color(0xFF0D47A1);
  static const Color textDark      = Color(0xFF1A2340);
  static const Color textGrey      = Color(0xFF6B7A99);
  static const Color textLight     = Color(0xFFBBC5D8);
  static const Color success       = Color(0xFF2E7D32);
  static const Color error         = Color(0xFFD32F2F);
  static const Color emergency     = Color(0xFFD32F2F);
  static const Color periodic      = Color(0xFF1565C0);

  static ThemeData get theme => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          secondary: accent,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        textTheme: GoogleFonts.cairoTextTheme(),
        appBarTheme: AppBarTheme(
          backgroundColor: primary,
          elevation: 0,
          titleTextStyle: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
      );
}
