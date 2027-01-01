import 'package:flutter/material.dart';

/// Semantic color extension for consistent clinical status & surface tokens.
@immutable
class PharmacyColors extends ThemeExtension<PharmacyColors> {
  final Color canvas;
  final Color surfaceSubtle;
  final Color borderSubtle;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color greyShapeLight;
  final Color greyShapeMid;

  const PharmacyColors({
    required this.canvas,
    required this.surfaceSubtle,
    required this.borderSubtle,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.greyShapeLight,
    required this.greyShapeMid,
  });

  static const lightDefaults = PharmacyColors(
    canvas: Color(0xFFF6F8FA),
    surfaceSubtle: Color(0xFFF1F5F8),
    borderSubtle: Color(0xFFE2E8EE),
    inkPrimary: Color(0xFF0F172A),
    inkSecondary: Color(0xFF475569),
    inkMuted: Color(0xFF64748B),
    success: Color(0xFF15803D),
    successSoft: Color(0xFFE6F6EC),
    warning: Color(0xFFB45309),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFBE123C),
    dangerSoft: Color(0xFFFFE4E8),
    info: Color(0xFF0369A1),
    infoSoft: Color(0xFFE0F2FE),
    greyShapeLight: Color(0xFFEDF1F5),
    greyShapeMid: Color(0xFFE2E8EE),
  );

  @override
  PharmacyColors copyWith({
    Color? canvas,
    Color? surfaceSubtle,
    Color? borderSubtle,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
    Color? greyShapeLight,
    Color? greyShapeMid,
  }) {
    return PharmacyColors(
      canvas: canvas ?? this.canvas,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      greyShapeLight: greyShapeLight ?? this.greyShapeLight,
      greyShapeMid: greyShapeMid ?? this.greyShapeMid,
    );
  }

  @override
  PharmacyColors lerp(ThemeExtension<PharmacyColors>? other, double t) {
    if (other is! PharmacyColors) return this;
    return PharmacyColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      greyShapeLight: Color.lerp(greyShapeLight, other.greyShapeLight, t)!,
      greyShapeMid: Color.lerp(greyShapeMid, other.greyShapeMid, t)!,
    );
  }
}

extension PharmacyThemeX on BuildContext {
  PharmacyColors get pharmacyColors =>
      Theme.of(this).extension<PharmacyColors>() ?? PharmacyColors.lightDefaults;
}

class AppTheme {
  static Color parseHexColor(String? hex, Color fallback) {
    if (hex == null) return fallback;
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (cleaned.length == 8) {
      final parsed = int.tryParse(cleaned, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  static ThemeData light({String? primaryHex, String? accentHex}) {
    final seed = parseHexColor(primaryHex, const Color(0xFF0F766E));
    final accent = parseHexColor(accentHex, const Color(0xFF0284C7));
    const tokens = PharmacyColors.lightDefaults;

    final baseScheme = ColorScheme.fromSeed(
      seedColor: seed,
      secondary: accent,
      brightness: Brightness.light,
    );
    final scheme = baseScheme.copyWith(
      primary: seed,
      secondary: accent,
      surface: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: tokens.canvas,
      surfaceContainer: tokens.surfaceSubtle,
      outlineVariant: tokens.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.canvas,
      extensions: const [tokens],
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: Color(0xFF0F172A),
        ),
        headlineSmall: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: Color(0xFF0F172A),
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: Color(0xFF0F172A),
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xFF0F172A),
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: Color(0xFF334155),
          height: 1.4,
        ),
        bodySmall: TextStyle(
          fontSize: 12.5,
          color: Color(0xFF64748B),
          height: 1.35,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: seed, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.danger, width: 1.3),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: tokens.borderSubtle),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: tokens.borderSubtle),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: tokens.borderSubtle),
        ),
      ),
    );
  }
}
