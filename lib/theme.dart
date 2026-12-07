import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class UtangColors {
  static const royalPurple = Color(0xFF7C3AED);
  static const confirmPurple = Color(0xFF672CE6);
  static const deepPurple = Color(0xFF451D8A);
  static const brightLavender = Color(0xFFA68CF9);
  static const lightLavender = Color(0xFFE1DBFF);
  static const softLavender = Color(0xFFCABEFE);
  static const midnightPurple = Color(0xFF11042A);
  static const mutedPurple = Color(0xFF7B7487);
  static const bodyText = Color(0xFF4A4455);
  static const background = Color(0xFFF8F7FF);
  static const segmentBg = Color(0xFFEDE8FF);
  static const toggleBg = Color(0xFFF0EBFF);
  static const surfaceLow = Color(0xFFF3EFFF);
  static const chipBg = Color(0xFFF4EAFF);
  static const chipText = Color(0xFF664CB4);
  static const error = Color(0xFFBA1A1A);
  static const errorBg = Color(0xFFFFDAD6);
  static const pendingText = Color(0xFF92400E);
  static const pendingIcon = Color(0xFFB45309);
  static const pendingBg = Color(0xFFFEF3C7);
  static const paidText = Color(0xFF065F46);
  static const paidIcon = Color(0xFF10B981);
  static const paidBg = Color(0xFFD1FAE5);
}

/// Short alias so screens can write C.royalPurple instead of UtangColors.royalPurple
typedef C = UtangColors;

/// Plus Jakarta Sans text style helper.
TextStyle ts(double size, {FontWeight w = FontWeight.w500, Color c = C.midnightPurple}) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: w, color: c);

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: C.background,
      colorScheme: ColorScheme.fromSeed(seedColor: C.royalPurple).copyWith(primary: C.royalPurple, surface: C.background),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      appBarTheme: const AppBarTheme(
        backgroundColor: C.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: C.midnightPurple,
      ),
    );
