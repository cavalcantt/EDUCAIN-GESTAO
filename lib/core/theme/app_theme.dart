import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Tema base do app. Poppins nos títulos + Inter no texto (10/2026: trocou
/// a Nunito, que parecia infantil/estranha).
abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.accent,
        surface: AppColors.surface,
        error: AppColors.danger,
      ),
      scaffoldBackgroundColor: AppColors.background,
    );

    // Só a família da fonte vem do google_fonts: o nunitoTextTheme() da v9
    // devolve o TextTheme do pacote material_ui, incompatível com o do
    // Flutter (erro de tipo). TextStyle/fontFamily é comum aos dois.
    // Inter no texto corrido (a mais legível em tela pequena) e Poppins nos
    // títulos (amigável, com personalidade — combina com o Quati).
    final corpo = base.textTheme.apply(
      fontFamily: GoogleFonts.inter().fontFamily,
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );
    final poppins = GoogleFonts.poppins().fontFamily;
    TextStyle? titulo(TextStyle? s) => s?.copyWith(fontFamily: poppins);
    final text = corpo.copyWith(
      displayLarge: titulo(corpo.displayLarge),
      displayMedium: titulo(corpo.displayMedium),
      displaySmall: titulo(corpo.displaySmall),
      headlineLarge: titulo(corpo.headlineLarge),
      headlineMedium: titulo(corpo.headlineMedium),
      headlineSmall: titulo(corpo.headlineSmall),
      titleLarge: titulo(corpo.titleLarge),
      titleMedium: titulo(corpo.titleMedium),
      titleSmall: titulo(corpo.titleSmall),
    );

    // telas que abrem por cima: deslizam no eixo horizontal com fade
    // (Material motion "shared axis"), igual em Android, iOS e web
    const deslize = SharedAxisPageTransitionsBuilder(
      transitionType: SharedAxisTransitionType.horizontal,
    );

    return base.copyWith(
      textTheme: text,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {for (final p in TargetPlatform.values) p: deslize},
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: AppColors.border, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primarySoft,
        labelTextStyle: WidgetStatePropertyAll(
          text.labelSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
