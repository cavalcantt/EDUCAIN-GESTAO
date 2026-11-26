// Números no padrão brasileiro: 2.875 · 91,2% · R$ 18.400,00.

String fmtInt(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => '.',
);

String fmtDec(num n, [int casas = 1]) {
  final s = n.toStringAsFixed(casas);
  final partes = s.split('.');
  final inteiro = fmtInt(int.parse(partes[0].replaceAll('-', '')));
  final sinal = n < 0 ? '-' : '';
  return partes.length == 1 ? '$sinal$inteiro' : '$sinal$inteiro,${partes[1]}';
}

String fmtPct(num n, [int casas = 1]) => '${fmtDec(n, casas)}%';

String fmtReais(num n, {bool centavos = false}) =>
    'R\$ ${fmtDec(n, centavos ? 2 : 0)}';

/// R$ 6,85 mi · R$ 431 mil · R$ 890
String fmtReaisCurto(num n) {
  if (n >= 1000000) return 'R\$ ${fmtDec(n / 1000000, 2)} mi';
  if (n >= 10000) return 'R\$ ${fmtInt(n / 1000)} mil';
  return fmtReais(n);
}

const mesesLetivos = [
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
];

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

/// 28/10/2026
String fmtData(DateTime d) =>
    '${_doisDigitos(d.day)}/${_doisDigitos(d.month)}/${d.year}';
