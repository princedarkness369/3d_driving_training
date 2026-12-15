import 'package:material_ui/material_ui.dart';

/// Dark Slate and Soft Light themes (specification 10.1).
class AppTheme {
  static const Color slate = Color(0xFF0F172A);
  static const Color softLight = Color(0xFFF8FAFC);

  static ThemeData get dark => _build(const ColorScheme.dark(
        primary: Color(0xFF38BDF8),
        onPrimary: slate,
        primaryContainer: Color(0xFF075985),
        onPrimaryContainer: softLight,
        secondary: Color(0xFF22C55E),
        onSecondary: slate,
        secondaryContainer: Color(0xFF334155),
        onSecondaryContainer: softLight,
        error: Color(0xFFEF4444),
        onError: slate,
        surface: slate,
        onSurface: Color(0xFFE2E8F0),
        onSurfaceVariant: Color(0xFFCBD5E1),
        surfaceContainerLow: Color(0xFF1E293B),
        surfaceContainer: Color(0xFF1E293B),
        surfaceContainerHigh: Color(0xFF273449),
        surfaceContainerHighest: Color(0xFF334155),
        outline: Color(0xFF94A3B8),
      ));

  static ThemeData get light => _build(const ColorScheme.light(
        primary: Color(0xFF1A4D8F),
        onPrimary: Colors.white,
        primaryContainer: Color(0xFFDCE9FA),
        onPrimaryContainer: slate,
        secondary: Color(0xFF15803D),
        onSecondary: Colors.white,
        secondaryContainer: Color(0xFFE2E8F0),
        onSecondaryContainer: slate,
        error: Color(0xFFB91C1C),
        onError: Colors.white,
        surface: softLight,
        onSurface: slate,
        onSurfaceVariant: Color(0xFF475569),
        surfaceContainerLow: Color(0xFFF1F5F9),
        surfaceContainer: Color(0xFFF1F5F9),
        surfaceContainerHigh: Color(0xFFE9EEF5),
        surfaceContainerHighest: Color(0xFFE2E8F0),
        outline: Color(0xFF64748B),
      ));

  static ThemeData _build(ColorScheme scheme) => ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
      );
}
