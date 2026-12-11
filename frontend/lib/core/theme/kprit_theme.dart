import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class KpritColors {
  // Brand Palette (matching kprit_campus_connect_design_system.md)
  static const Color navy = Color(0xFF0F2647);
  static const Color navyContainer = Color(0xFFD6E3FF);
  static const Color onNavyContainer = Color(0xFF021B3C);

  static const Color royalBlue = Color(0xFF1D4ED8);
  static const Color royalBlueContainer = Color(0xFFDCE1FF);
  static const Color onRoyalBlueContainer = Color(0xFF001551);

  static const Color campusOrange = Color(0xFFB84D00);
  static const Color orangeBright = Color(0xFFF97316);
  static const Color accentContainer = Color(0xFFFFEDE6);
  static const Color onAccentContainer = Color(0xFF552100);

  // Surfaces
  static const Color background = Color(0xFFF7F9FB);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF2F4F6);
  static const Color surfaceContainer = Color(0xFFECEEF0);
  static const Color surfaceHigh = Color(0xFFE6E8EA);

  // Text & Borders
  static const Color onSurface = Color(0xFF191C1E);
  static const Color onSurfaceVariant = Color(0xFF44474E);
  static const Color outline = Color(0xFF70727A);
  static const Color outlineVariant = Color(0xFFC4C6CF);

  // Semantic
  static const Color success = Color(0xFF15803D);
  static const Color successContainer = Color(0xFFDCFCE7);
  static const Color onSuccessContainer = Color(0xFF14532D);

  static const Color warning = Color(0xFFB45309);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF78350F);

  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF410002);
}

class KpritSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

class KpritMotion {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Curve decelerate = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve accelerate = Cubic(0.3, 0.0, 1.0, 1.0);
}

class KpritTypography {
  static TextStyle heading(double size, {FontWeight weight = FontWeight.w600, Color color = KpritColors.onSurface}) {
    return GoogleFonts.poppins(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: size >= 24 ? -0.25 : -0.1,
    );
  }

  static TextStyle body(double size, {FontWeight weight = FontWeight.w400, Color color = KpritColors.onSurface}) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle mono(double size, {Color color = KpritColors.onSurface}) {
    return GoogleFonts.splineSansMono(
      fontSize: size,
      fontWeight: FontWeight.w500,
      color: color,
      letterSpacing: 0.2,
    );
  }
}

class KpritTheme {
  static ThemeData light({bool allowRuntimeFonts = true}) {
    GoogleFonts.config.allowRuntimeFetching = allowRuntimeFonts;

    final colorScheme = const ColorScheme.light(
      primary: KpritColors.navy,
      onPrimary: Colors.white,
      primaryContainer: KpritColors.navyContainer,
      onPrimaryContainer: KpritColors.onNavyContainer,
      secondary: KpritColors.royalBlue,
      onSecondary: Colors.white,
      secondaryContainer: KpritColors.royalBlueContainer,
      onSecondaryContainer: KpritColors.onRoyalBlueContainer,
      tertiary: KpritColors.campusOrange,
      onTertiary: Colors.white,
      tertiaryContainer: KpritColors.accentContainer,
      onTertiaryContainer: KpritColors.onAccentContainer,
      error: KpritColors.error,
      onError: Colors.white,
      errorContainer: KpritColors.errorContainer,
      onErrorContainer: KpritColors.onErrorContainer,
      surface: KpritColors.background,
      onSurface: KpritColors.onSurface,
      onSurfaceVariant: KpritColors.onSurfaceVariant,
      outline: KpritColors.outline,
      outlineVariant: KpritColors.outlineVariant,
    );

    final baseTextTheme = GoogleFonts.interTextTheme();
    final textTheme = baseTextTheme.copyWith(
      displaySmall: KpritTypography.heading(28, weight: FontWeight.w700),
      headlineMedium: KpritTypography.heading(24, weight: FontWeight.w600),
      headlineSmall: KpritTypography.heading(20, weight: FontWeight.w600),
      titleLarge: KpritTypography.heading(17, weight: FontWeight.w600),
      titleMedium: KpritTypography.heading(15, weight: FontWeight.w600),
      bodyLarge: KpritTypography.body(16),
      bodyMedium: KpritTypography.body(14),
      bodySmall: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
      labelLarge: KpritTypography.body(14, weight: FontWeight.w600),
      labelMedium: KpritTypography.body(12, weight: FontWeight.w600),
      labelSmall: KpritTypography.body(11, weight: FontWeight.w600),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: KpritColors.background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: KpritColors.surfaceCard,
        foregroundColor: KpritColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: KpritTypography.heading(18, weight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: KpritColors.surfaceCard,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: KpritColors.outlineVariant.withValues(alpha: 0.45)),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: KpritColors.surfaceCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: KpritColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: KpritColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: KpritColors.royalBlue, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: KpritColors.error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: KpritColors.navy,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: KpritTypography.body(14, weight: FontWeight.w600, color: Colors.white),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: KpritColors.navy,
          side: const BorderSide(color: KpritColors.outlineVariant),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: KpritTypography.body(14, weight: FontWeight.w600, color: KpritColors.navy),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2D3133),
        contentTextStyle: KpritTypography.body(13, weight: FontWeight.w500, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
    );
  }
}
