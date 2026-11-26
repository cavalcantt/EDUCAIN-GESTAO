import 'package:flutter/material.dart';

/// Paleta lilás: fundo #E9EBFE (escolhido pelo usuário), índigo nos botões
/// (mesma família, com contraste pra texto branco) e laranja-manga nas
/// recompensas 🥭. Tons calmos, baixo contraste sensorial (TEA/TDAH).
abstract final class AppColors {
  // Marca
  static const primary = Color(0xFF4F5BD5); // índigo
  static const primarySoft = Color(0xFFE9EBFE); // lilás (cor do app)
  static const accent = Color(0xFFFFA62B); // manga (moeda, recompensas)
  static const accentSoft = Color(0xFFFFF1DC);

  /// Degradê do topo/fundo das telas principais.
  static const heroTopo = Color(0xFFE9EBFE);
  static const heroBase = Color(0xFFF8F8FF);

  /// Balão das mensagens do assistente no chat.
  static const balaoAssistente = Color(0xFFFFF1F6);

  // Áreas do app (sempre em tom pastel quando usadas como fundo)
  static const atividades = Color(0xFF3FAE8C);
  static const jogos = Color(0xFFFF8A5B);
  static const diario = Color(0xFF6C8CE6);
  static const relaxamento = Color(0xFF4BB3D9);
  static const aprendizado = Color(0xFFA77BDB);

  // Neutros
  static const background = Color(0xFFF8F8FF);
  static const surface = Colors.white;
  static const textPrimary = Color(0xFF1F2340);
  static const textSecondary = Color(0xFF6B7090);
  static const border = Color(0xFFE3E5F5);

  /// Botão principal desabilitado (antes de preencher o formulário).
  static const primaryDisabled = Color(0xFFB9BEEB);

  // Estados
  static const success = Color(0xFF3FAE8C);
  static const warning = Color(0xFFF2A93B);
  static const danger = Color(0xFFE5675F);
  static const dangerSoft = Color(0xFFFDECEA);
}
