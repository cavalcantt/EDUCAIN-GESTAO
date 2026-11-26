import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'cores_gestao.dart';

/// Tema do EducaIN: o mesmo acabamento do Quati Pro (Inter no texto,
/// Poppins nos títulos, cantos de 10-14, bordas finas), em azul.
ThemeData temaGestao() {
  final base = AppTheme.light;
  ButtonStyle compacto(ButtonStyle? s) => (s ?? const ButtonStyle()).copyWith(
    minimumSize: const WidgetStatePropertyAll(Size(48, 38)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
    ),
  );
  final borda = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: CorGestao.border),
  );
  final esquema = base.colorScheme.copyWith(
    primary: CorGestao.primary,
    onPrimary: Colors.white,
    primaryContainer: CorGestao.primarySoft,
    onPrimaryContainer: CorGestao.primary,
    secondary: CorGestao.accent,
    secondaryContainer: CorGestao.primarySoft,
    onSecondaryContainer: CorGestao.primary,
    error: CorGestao.danger,
    surface: CorGestao.surface,
    onSurface: CorGestao.textPrimary,
    onSurfaceVariant: CorGestao.textSecondary,
    outline: CorGestao.border,
    outlineVariant: CorGestao.border,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: CorGestao.surface,
    surfaceContainerLow: CorGestao.background,
    surfaceContainer: CorGestao.background,
    surfaceContainerHigh: CorGestao.background,
    surfaceContainerHighest: const Color(0xFFEFEEE9),
  );
  final texto = base.textTheme.apply(
    bodyColor: CorGestao.textPrimary,
    displayColor: CorGestao.textPrimary,
  );
  TextStyle? m(TextStyle? s) =>
      s?.fontSize == null ? s : s!.copyWith(fontSize: s.fontSize! * .9);
  // telas que abrem por cima: "fade through" (Material motion)
  const transicao = FadeThroughPageTransitionsBuilder();
  return base.copyWith(
    colorScheme: esquema,
    scaffoldBackgroundColor: CorGestao.background,
    dividerColor: CorGestao.border,
    dividerTheme: const DividerThemeData(color: CorGestao.border),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: CorGestao.primary,
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {for (final p in TargetPlatform.values) p: transicao},
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: CorGestao.primarySoft,
      backgroundColor: CorGestao.surface,
      side: const BorderSide(color: CorGestao.border),
      labelStyle: const TextStyle(fontSize: 12.5, color: CorGestao.textPrimary),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      indicatorColor: CorGestao.primarySoft,
      backgroundColor: CorGestao.surface,
    ),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: CorGestao.background,
      foregroundColor: CorGestao.textPrimary,
    ),
    visualDensity: VisualDensity.compact,
    textTheme: texto.copyWith(
      headlineSmall: m(texto.headlineSmall),
      titleLarge: m(texto.titleLarge),
      titleMedium: texto.titleMedium?.copyWith(fontSize: 14),
      titleSmall: m(texto.titleSmall),
      bodyLarge: texto.bodyLarge?.copyWith(fontSize: 14),
      bodyMedium: m(texto.bodyMedium),
      bodySmall: m(texto.bodySmall),
      labelLarge: m(texto.labelLarge),
      labelMedium: m(texto.labelMedium),
      labelSmall: m(texto.labelSmall),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: compacto(base.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: compacto(base.outlinedButtonTheme.style).copyWith(
        side: const WidgetStatePropertyAll(BorderSide(color: CorGestao.border)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: compacto(base.textButtonTheme.style),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: CorGestao.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: CorGestao.border),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      isDense: true,
      filled: true,
      fillColor: CorGestao.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: borda,
      enabledBorder: borda,
      focusedBorder: borda.copyWith(
        borderSide: const BorderSide(color: CorGestao.primary, width: 1.6),
      ),
    ),
  );
}
