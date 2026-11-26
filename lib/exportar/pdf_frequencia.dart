import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../dados/frequencia_gestao.dart';
import '../formato.dart';
import 'pdf_relatorio.dart' show latin1;

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _cinza = PdfColor.fromInt(0xFF6B7280);
const _borda = PdfColor.fromInt(0xFFD1D5DB);
const _meses = [
  'Jan',
  'Fev',
  'Mar',
  'Abr',
  'Mai',
  'Jun',
  'Jul',
  'Ago',
  'Set',
  'Out',
  'Nov',
  'Dez',
];

pw.Widget _t(
  String s, {
  double tam = 8,
  PdfColor? cor,
  bool negrito = false,
  pw.TextAlign? alinhar,
}) => pw.Text(
  latin1(s),
  textAlign: alinhar,
  style: pw.TextStyle(
    fontSize: tam,
    color: cor,
    fontWeight: negrito ? pw.FontWeight.bold : null,
  ),
);

pw.Widget _cabecalho(
  String orgao,
  String titulo,
  String sub, {
  Uint8List? logo,
}) => pw.Container(
  padding: const pw.EdgeInsets.only(bottom: 6),
  margin: const pw.EdgeInsets.only(bottom: 8),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _azul, width: 1.5)),
  ),
  child: pw.Row(
    children: [
      if (logo != null) ...[
        pw.Image(pw.MemoryImage(logo), height: 40),
        pw.SizedBox(width: 8),
      ],
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _t(orgao, tam: 10, cor: _azul, negrito: true),
            _t(titulo, tam: 11, negrito: true),
            _t(sub, cor: _cinza),
          ],
        ),
      ),
      _t('Emitido em ${fmtData(DateTime.now())}', cor: _cinza),
    ],
  ),
);

pw.Widget _rodape(pw.Context c) => pw.Align(
  alignment: pw.Alignment.centerRight,
  child: _t(
    'Página ${c.pageNumber} de ${c.pagesCount} · emitido em ${fmtData(DateTime.now())}',
    tam: 7,
    cor: _cinza,
  ),
);

pw.Widget _tabela(
  List<String> cab,
  List<List<String>> linhas, {
  double tam = 7,
}) => pw.TableHelper.fromTextArray(
  headers: [for (final c in cab) latin1(c)],
  data: [
    for (final l in linhas) [for (final v in l) latin1(v)],
  ],
  headerStyle: pw.TextStyle(fontSize: tam, fontWeight: pw.FontWeight.bold),
  cellStyle: pw.TextStyle(fontSize: tam),
  border: pw.TableBorder.all(color: _borda, width: .5),
  cellPadding: const pw.EdgeInsets.all(2),
  cellAlignment: pw.Alignment.center,
);

String legendaSiglas(List<TipoFalta> tipos) =>
    tipos.map((t) => '${t.sigla} = ${t.nome}').join(' · ');

/// Ficha 100: frente com a frequência dia a dia e o tempo acumulado; verso
/// com unidades de atuação, observação, tempo anterior e legendas (773 a 778).
Future<Uint8List> gerarPdfFicha100({
  required String orgao,
  required String escola,
  required Servidor s,
  required int ano,
  required List<MesFicha100> meses,
  required List<TipoFalta> tipos,
  required DadosFicha100 dados,
}) async {
  final doc = pw.Document(
    title: latin1('Ficha 100 $ano — ${s.nome}'),
    author: 'EducaIN',
  );
  final colunas = [
    for (final t in tipos)
      if (t.ficha100) t.sigla,
  ];
  final fmt = PdfPageFormat.a4.landscape;
  doc.addPage(
    pw.Page(
      pageFormat: fmt,
      margin: const pw.EdgeInsets.all(20),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _cabecalho(
            orgao,
            'REGISTRO DE FREQUÊNCIA — FICHA 100',
            'Ano letivo $ano · $escola',
          ),
          _t(
            '${s.nome} · nascimento ${s.nascimento.isEmpty ? '-' : s.nascimento} · escolaridade ${s.escolaridade.isEmpty ? '-' : s.escolaridade} · '
            'cargo ${s.cargo} · início de exercício ${fmtData(s.inicioContrato)} · vínculo ${s.vinculo.sigla} · CPF ${s.cpf} · matrícula ${s.matricula} · '
            'sede: $escola · município Guararapes/SP · função ${s.funcao} · acumula cargo: ${s.acumulaCargo ? 'sim' : 'não'}',
          ),
          pw.SizedBox(height: 6),
          _tabela(
            [
              'Mês',
              for (var d = 1; d <= 31; d++) '$d',
              'Ef.',
              ...colunas,
              'Bruto',
              'Líq.',
              'UE',
            ],
            [
              for (final m in meses) ...[
                [
                  _meses[m.mes - 1],
                  for (var d = 0; d < 31; d++)
                    d < m.siglas.length
                        ? (m.siglas[d].isEmpty ? '.' : m.siglas[d])
                        : '',
                  '${m.efetivo}',
                  for (final c in colunas) m.afastamentos[c]?.toString() ?? '',
                  '${m.bruto}',
                  '${m.liquido}',
                  '${m.ue}',
                ],
                // marca entre os semestres (778)
                if (m.mes == 6)
                  [
                    '1º semestre',
                    for (var d = 0; d < 31; d++) '',
                    '',
                    for (final _ in colunas) '',
                    '',
                    '',
                    '',
                  ],
              ],
              [
                'Total',
                for (var d = 0; d < 31; d++) '',
                '${meses.fold(0, (a, m) => a + m.efetivo)}',
                for (final c in colunas)
                  '${meses.fold(0, (a, m) => a + (m.afastamentos[c] ?? 0))}',
                '${meses.fold(0, (a, m) => a + m.bruto)}',
                '${meses.fold(0, (a, m) => a + m.liquido)}',
                '${meses.fold(0, (a, m) => a + m.ue)}',
              ],
            ],
            tam: 5.5,
          ),
          pw.Spacer(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              for (final a in [
                'Carimbo e assinatura do(a) gestor(a)',
                'Carimbo e assinatura do responsável pelas informações',
              ])
                pw.Column(
                  children: [
                    pw.Container(
                      width: 220,
                      height: .6,
                      color: PdfColors.black,
                    ),
                    _t(a),
                  ],
                ),
            ],
          ),
        ],
      ),
    ),
  );
  doc.addPage(
    pw.Page(
      pageFormat: fmt,
      margin: const pw.EdgeInsets.all(20),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _cabecalho(orgao, 'FICHA 100 — VERSO', '${s.nome} · $ano'),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: _tabela(
                  ['Ano', 'Unidade de atuação', 'Critério'],
                  [
                    for (final (a, u, c) in dados.unidadesAtuacao) ['$a', u, c],
                    if (dados.unidadesAtuacao.isEmpty) ['-', '-', '-'],
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _t('Observação', negrito: true),
                    _t(dados.observacao.isEmpty ? '-' : dados.observacao),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          _t('Tempo anterior (contagem)', negrito: true),
          _tabela(
            [...dados.tempoAnterior.keys, 'Total'],
            [
              [
                for (final v in dados.tempoAnterior.values) '$v',
                '${dados.tempoAnterior.values.fold(0, (a, b) => a + b)}',
              ],
            ],
          ),
          pw.SizedBox(height: 10),
          _t(
            'Legenda: ${legendaSiglas(tipos)} · . = frequente · - = antes do exercício',
            cor: _cinza,
          ),
          pw.Spacer(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              for (final a in [
                'Carimbo e assinatura do(a) gestor(a)',
                'Carimbo e assinatura do responsável',
              ])
                pw.Column(
                  children: [
                    pw.Container(
                      width: 220,
                      height: .6,
                      color: PdfColors.black,
                    ),
                    _t(a),
                  ],
                ),
            ],
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

/// Tabela genérica com cabeçalho, paginação e legenda (739, 740, 762, 765, 766).
Future<Uint8List> gerarPdfTabelaFrequencia({
  required String orgao,
  required String titulo,
  required String subtitulo,
  required List<String> colunas,
  required List<List<String>> linhas,
  String legenda = '',
  bool paisagem = true,
  Uint8List? logo,
}) async {
  final doc = pw.Document(title: latin1(titulo), author: 'EducaIN');
  doc.addPage(
    pw.MultiPage(
      pageFormat: paisagem ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      header: (_) => _cabecalho(orgao, titulo, subtitulo, logo: logo),
      footer: _rodape,
      build: (_) => [
        _tabela(colunas, linhas),
        if (legenda.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          _t('Legenda: $legenda', cor: _cinza),
        ],
      ],
    ),
  );
  return doc.save();
}

/// Lista de presença do HTPC com código de barras por profissional (750).
Future<Uint8List> gerarPdfListaHtpc({
  required String orgao,
  required EventoHtpc e,
  required List<(Servidor, String)> participantes,
}) async {
  final doc = pw.Document(
    title: latin1('Lista de presença — ${e.nome}'),
    author: 'EducaIN',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => _cabecalho(
        orgao,
        'LISTA DE PRESENÇA — ${e.nome}',
        '${fmtData(e.data)} · ${e.periodo}',
      ),
      footer: _rodape,
      build: (_) => [
        for (final (s, escola) in participantes)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 6),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _borda, width: .5),
              ),
            ),
            child: pw.Row(
              children: [
                pw.SizedBox(
                  width: 150,
                  height: 34,
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.code128(),
                    data: s.matricula,
                    textStyle: const pw.TextStyle(fontSize: 7),
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _t(s.nome, tam: 9, negrito: true),
                      _t(escola, cor: _cinza),
                    ],
                  ),
                ),
                pw.Container(width: 160, height: .6, color: PdfColors.black),
              ],
            ),
          ),
      ],
    ),
  );
  return doc.save();
}
