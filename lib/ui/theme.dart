import 'package:flutter/material.dart';

import '../domain/reorder.dart';

/// Built for the evening before the beat: an owner going down a list of a
/// hundred-odd items on a cheap phone. Large type, large tap targets, one
/// accent colour, and colour that always repeats what the words say.
class AppTheme {
  AppTheme._();

  static const Color accent = Color(0xFFB45309);
  static const double tapTarget = 52;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    const rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.copyWith(
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 17),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, tapTarget),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape: rounded,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, tapTarget),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: rounded,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide.none,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// The ink for a verdict. Always paired with the verdict's own words.
  static Color verdictInk(Verdict v, ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    switch (v) {
      case Verdict.runsOut:
        return dark ? const Color(0xFFFF8A80) : const Color(0xFFB42318);
      case Verdict.buy:
        return scheme.primary;
      case Verdict.enough:
        return dark ? const Color(0xFF7BDCA0) : const Color(0xFF15803D);
      case Verdict.overstock:
        return dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
      case Verdict.noSales:
        return scheme.onSurfaceVariant;
    }
  }
}
