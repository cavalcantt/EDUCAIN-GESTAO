import 'package:flutter/material.dart';

/// Cores do EducaIN: os mesmos neutros quentes e estados do Quati Pro, com o
/// azul institucional como cor principal.
abstract final class CorGestao {
  static const primary = Color(0xFF2563EB);
  static const primarySoft = Color(0xFFE8EFFD);
  static const primaryEscuro = Color(0xFF1E3A8A);
  static const gradiente = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1D4ED8), Color(0xFF0891B2)],
  );

  static const accent = Color(0xFFEAB308);
  static const accentSoft = Color(0xFFFEF6D8);

  // neutros (quentes, como no Pro)
  static const background = Color(0xFFF7F7F4);
  static const surface = Colors.white;
  static const textPrimary = Color(0xFF1C1B18);
  static const textSecondary = Color(0xFF6B6960);
  static const border = Color(0xFFE6E4DE);

  // estados
  static const success = Color(0xFF16A34A);
  static const successSoft = Color(0xFFE7F4EA);
  static const warning = Color(0xFFCA8A04);
  static const warningSoft = Color(0xFFFEF6D8);
  static const danger = Color(0xFFDC2626);
  static const dangerSoft = Color(0xFFFDE8E8);

  // apoio (gráficos e etapas)
  static const roxo = Color(0xFF7C3AED);
  static const roxoSoft = Color(0xFFF1EAFE);
  static const ciano = Color(0xFF0891B2);
  static const laranja = Color(0xFFEA580C);
  static const rosa = Color(0xFFDB2777);

  /// Verde ≥ 90%, amarelo ≥ 75%, vermelho abaixo (75% é o mínimo da LDB).
  static Color frequencia(double p) => p >= 90
      ? success
      : p >= 75
      ? warning
      : danger;

  static Color nota(double n) => n >= 7
      ? success
      : n >= 6
      ? warning
      : danger;
}
