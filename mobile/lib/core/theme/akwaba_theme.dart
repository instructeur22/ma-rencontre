import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class AkwabaColors {
  static const Color canvas = Color(0xFFFAF6F0);
  static const Color warm = Color(0xFFF2EAE0);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceTinted = Color(0xFFFFFDF9);
  static const Color chatStream = Color(0xFFFBF8F3);

  static const Color ink = Color(0xFF1F1510);
  static const Color inkSoft = Color(0xFF54453C);
  static const Color inkMuted = Color(0xFF76655B);

  static const Color terracotta = Color(0xFFC84B24);
  static const Color terracottaDeep = Color(0xFFA53816);
  static const Color terracottaSoft = Color(0xFFFCECE6);

  static const Color gold = Color(0xFFB67F1F);
  static const Color goldSoft = Color(0xFFFBF3DF);

  static const Color lagoon = Color(0xFF1A6B54);
  static const Color lagoonSoft = Color(0xFFE5F4EE);

  static const Color border = Color(0xFFE5D9CA);
  static const Color borderStrong = Color(0xFFD1C0AA);

  static const Color danger = Color(0xFF991B1B);
  static const Color dangerDark = Color(0xFF7F1D1D);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  static const Color scamBg = Color(0xFFFFF3CD);
  static const Color scamInk = Color(0xFF664D03);
  static const Color scamBorder = Color(0xFFFFE69C);

  static const Color onlinePulse = Color(0xFF16A34A);
}

abstract final class AkwabaRadii {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double pill = 999;
}

abstract final class AkwabaTheme {
  static ThemeData light({bool useGoogleFonts = true}) {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AkwabaColors.terracotta,
      onPrimary: Colors.white,
      primaryContainer: AkwabaColors.terracottaSoft,
      onPrimaryContainer: AkwabaColors.terracottaDeep,
      secondary: AkwabaColors.lagoon,
      onSecondary: Colors.white,
      secondaryContainer: AkwabaColors.lagoonSoft,
      onSecondaryContainer: AkwabaColors.lagoon,
      tertiary: AkwabaColors.gold,
      onTertiary: Colors.white,
      tertiaryContainer: AkwabaColors.goldSoft,
      onTertiaryContainer: AkwabaColors.ink,
      error: AkwabaColors.danger,
      onError: Colors.white,
      errorContainer: AkwabaColors.dangerBg,
      onErrorContainer: AkwabaColors.dangerDark,
      surface: AkwabaColors.surface,
      onSurface: AkwabaColors.ink,
      surfaceContainerLowest: AkwabaColors.surface,
      surfaceContainerLow: AkwabaColors.surfaceTinted,
      surfaceContainer: AkwabaColors.warm,
      surfaceContainerHigh: AkwabaColors.warm,
      surfaceContainerHighest: AkwabaColors.border,
      onSurfaceVariant: AkwabaColors.inkSoft,
      outline: AkwabaColors.border,
      outlineVariant: AkwabaColors.borderStrong,
      shadow: Color(0x141F1510),
      scrim: Color(0x661F1510),
      inverseSurface: AkwabaColors.ink,
      onInverseSurface: AkwabaColors.canvas,
      inversePrimary: AkwabaColors.terracottaSoft,
    );

    final baseTheme = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AkwabaColors.canvas,
    );

    final baseTextTheme = baseTheme.textTheme;

    TextStyle bodyStyle(TextStyle? base, {Color? color, FontWeight? weight}) {
      final styled = (base ?? const TextStyle()).copyWith(
        color: color,
        fontWeight: weight,
      );
      return useGoogleFonts
          ? GoogleFonts.plusJakartaSans(textStyle: styled)
          : styled;
    }

    TextStyle displayStyle(double size, FontWeight weight, {double? height}) {
      final base = TextStyle(
        fontSize: size,
        fontWeight: weight,
        height: height,
        color: AkwabaColors.ink,
      );
      return useGoogleFonts
          ? GoogleFonts.fraunces(textStyle: base)
          : base;
    }

    final textTheme = baseTextTheme.copyWith(
      displayLarge: displayStyle(34, FontWeight.w700, height: 1.15),
      displayMedium: displayStyle(30, FontWeight.w700, height: 1.15),
      displaySmall: displayStyle(26, FontWeight.w700, height: 1.2),
      headlineLarge: displayStyle(28, FontWeight.w700, height: 1.15),
      headlineMedium: displayStyle(24, FontWeight.w700, height: 1.2),
      headlineSmall: displayStyle(20, FontWeight.w700, height: 1.25),
      titleLarge: displayStyle(18, FontWeight.w700, height: 1.25),
      titleMedium: bodyStyle(
        baseTextTheme.titleMedium,
        color: AkwabaColors.ink,
        weight: FontWeight.w700,
      ),
      titleSmall: bodyStyle(
        baseTextTheme.titleSmall,
        color: AkwabaColors.ink,
        weight: FontWeight.w600,
      ),
      bodyLarge: bodyStyle(baseTextTheme.bodyLarge, color: AkwabaColors.ink),
      bodyMedium: bodyStyle(
        baseTextTheme.bodyMedium,
        color: AkwabaColors.inkSoft,
      ),
      bodySmall: bodyStyle(
        baseTextTheme.bodySmall,
        color: AkwabaColors.inkMuted,
      ),
      labelLarge: bodyStyle(
        baseTextTheme.labelLarge,
        weight: FontWeight.w700,
      ),
      labelMedium: bodyStyle(baseTextTheme.labelMedium),
      labelSmall: bodyStyle(baseTextTheme.labelSmall),
    );

    return baseTheme.copyWith(
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AkwabaColors.surface,
        foregroundColor: AkwabaColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AkwabaColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AkwabaRadii.md),
          side: const BorderSide(color: AkwabaColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AkwabaColors.terracotta,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AkwabaColors.terracotta,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AkwabaColors.ink,
          side: const BorderSide(color: AkwabaColors.borderStrong),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AkwabaColors.surfaceTinted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
          borderSide: const BorderSide(color: AkwabaColors.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
          borderSide: const BorderSide(color: AkwabaColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
          borderSide: const BorderSide(color: AkwabaColors.terracotta, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
          borderSide: const BorderSide(color: AkwabaColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
          borderSide: const BorderSide(color: AkwabaColors.danger, width: 1.6),
        ),
        labelStyle: const TextStyle(color: AkwabaColors.inkSoft),
        hintStyle: const TextStyle(color: AkwabaColors.inkMuted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AkwabaColors.surface,
        indicatorColor: AkwabaColors.terracottaSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? AkwabaColors.terracottaDeep : AkwabaColors.inkSoft,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? AkwabaColors.terracotta : AkwabaColors.inkSoft,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: AkwabaColors.border,
        thickness: 1,
      ),
    );
  }
}
