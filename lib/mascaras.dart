// Máscaras de digitação (CPF, telefone, data, NIS) e leitura dos valores
// digitados no padrão brasileiro.

import 'package:flutter/services.dart';

/// Formata só os dígitos no [padroes] ('#' é dígito). Usa o primeiro padrão
/// que comporta o que foi digitado: telefone fixo e celular no mesmo campo.
class MascaraNumerica extends TextInputFormatter {
  const MascaraNumerica(this.padroes);
  final List<String> padroes;

  static const cpf = MascaraNumerica(['###.###.###-##']);
  static const data = MascaraNumerica(['##/##/####']);
  static const telefone = MascaraNumerica([
    '(##) ####-####',
    '(##) #####-####',
  ]);
  static const nis = MascaraNumerica(['###.#####.##-#']);
  static const cep = MascaraNumerica(['#####-###']);
  static const cnpj = MascaraNumerica(['##.###.###/####-##']);
  static const cns = MascaraNumerica(['### #### #### ####']);
  static const certidao = MascaraNumerica([
    '###### ## ## #### # ##### ### ####### ##',
  ]);

  static int _vagas(String p) => '#'.allMatches(p).length;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antigo,
    TextEditingValue novo,
  ) {
    var d = novo.text.replaceAll(RegExp(r'\D'), '');
    // apagou só um separador: apaga o dígito antes dele
    final antes = antigo.text.replaceAll(RegExp(r'\D'), '');
    if (novo.text.length < antigo.text.length && d == antes && d.isNotEmpty) {
      d = d.substring(0, d.length - 1);
    }
    final padrao = padroes.firstWhere(
      (p) => _vagas(p) >= d.length,
      orElse: () => padroes.last,
    );
    if (d.length > _vagas(padrao)) d = d.substring(0, _vagas(padrao));
    final b = StringBuffer();
    var i = 0;
    for (final ch in padrao.split('')) {
      if (i >= d.length) break;
      b.write(ch == '#' ? d[i++] : ch);
    }
    final t = b.toString();
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}

/// Dígitos verificadores do CPF.
bool cpfValido(String v) {
  final d = v.replaceAll(RegExp(r'\D'), '');
  if (d.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(d)) return false;
  int dv(int n) {
    var s = 0;
    for (var i = 0; i < n; i++) {
      s += int.parse(d[i]) * (n + 1 - i);
    }
    final r = s * 10 % 11;
    return r == 10 ? 0 : r;
  }

  return dv(9) == int.parse(d[9]) && dv(10) == int.parse(d[10]);
}

/// dd/mm/aaaa → data (null se não for uma data de verdade).
DateTime? lerData(String v) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(v.trim());
  if (m == null) return null;
  final d = int.parse(m[1]!), mes = int.parse(m[2]!), a = int.parse(m[3]!);
  final data = DateTime(a, mes, d);
  if (data.day != d || data.month != mes || a < 1900) return null;
  return data;
}

/// "1.234,56" ou "1234.5" → 1234.56
double? lerReais(String v) {
  final t = v.replaceAll(RegExp(r'[^\d,.]'), '');
  if (t.isEmpty) return null;
  final normal = t.contains(',')
      ? t.replaceAll('.', '').replaceAll(',', '.')
      : t;
  return double.tryParse(normal);
}

/// Dígitos verificadores do CNPJ.
bool cnpjValido(String v) {
  final d = v.replaceAll(RegExp(r'\D'), '');
  if (d.length != 14 || RegExp(r'^(\d)\1{13}$').hasMatch(d)) return false;
  int dv(int n) {
    const pesos = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    var s = 0;
    for (var i = 0; i < n; i++) {
      s += int.parse(d[i]) * pesos[pesos.length - n + i];
    }
    final r = s % 11;
    return r < 2 ? 0 : 11 - r;
  }

  return dv(12) == int.parse(d[12]) && dv(13) == int.parse(d[13]);
}
