import 'package:material_ui/material_ui.dart';

const navy = Color(0xFF020F3A);

/// The colors of IngUn Explorer, so the two feel like one family.
ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final accent = dark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
  final cs = ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E), brightness: b).copyWith(
    primary: accent,
    onPrimary: dark ? const Color(0xFF042F2B) : Colors.white,
    primaryContainer: dark ? const Color(0xFF123C38) : const Color(0xFFD9F5EF),
    onPrimaryContainer: dark ? const Color(0xFFBFF5EA) : const Color(0xFF0B4F4A),
    surface: dark ? const Color(0xFF151A19) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF0F1312) : const Color(0xFFF3F6F5),
    surfaceContainer: dark ? const Color(0xFF1B2120) : const Color(0xFFF3F6F5),
    surfaceContainerHigh: dark ? const Color(0xFF222928) : Colors.white,
    surfaceContainerHighest: dark ? const Color(0xFF2B3332) : const Color(0xFFE7ECEB),
    onSurface: dark ? const Color(0xFFE6ECEA) : const Color(0xFF17201E),
    onSurfaceVariant: dark ? const Color(0xFFA0ACA9) : const Color(0xFF566360),
    outline: dark ? const Color(0xFF5B6764) : const Color(0xFF8A9794),
    outlineVariant: dark ? const Color(0xFF29312F) : const Color(0xFFDDE4E2),
  );
  final line = OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: cs.outlineVariant));
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return ThemeData(
    colorScheme: cs,
    brightness: b,
    fontFamily: 'Anuphan',
    scaffoldBackgroundColor: cs.surfaceContainerLow,
    dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: button, minimumSize: const Size(64, 46))),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: button, minimumSize: const Size(64, 44), side: BorderSide(color: cs.outlineVariant)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, width: 420),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: cs.surface, indicatorColor: cs.primaryContainer),
    navigationRailTheme: NavigationRailThemeData(backgroundColor: cs.surface, indicatorColor: cs.primaryContainer),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: cs.surface, border: line, enabledBorder: line, helperMaxLines: 3, errorMaxLines: 3),
  );
}
