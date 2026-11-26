import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../dados/calendario_gestao.dart';
import '../formato.dart';
import 'pdf_relatorio.dart' show latin1;

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _cinza = PdfColor.fromInt(0xFF6B7280);
const _borda = PdfColor.fromInt(0xFFE6E4DE);

const nomesMeses = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

/// Calendário para imprimir: os 12 meses com a legenda de cada dia, os
/// bimestres e semestres com os dias letivos, eventos, observações e quem
/// fez cada fase (enviou, ratificou, homologou) e quando.
Future<Uint8List> gerarPdfCalendario({
  required CalendarioEscolar calendario,
  required Map<String, LegendaCalendario> legendas,
  required String escola,
  required DateTime emitidoEm,
}) async {
  final c = calendario;
  final doc = pw.Document(title: latin1(c.nome), author: 'EducaIN');

  pw.Widget texto(
    String s, {
    double tam = 9,
    PdfColor? cor,
    bool negrito = false,
  }) => pw.Text(
    latin1(s),
    style: pw.TextStyle(
      fontSize: tam,
      color: cor,
      fontWeight: negrito ? pw.FontWeight.bold : null,
    ),
  );

  pw.Widget secao(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
    child: texto(t.toUpperCase(), tam: 8.5, cor: _azul, negrito: true),
  );

  PdfColor corPdf(LegendaCalendario l) => PdfColor.fromInt(l.cor.toARGB32());

  pw.Widget mes(int m) {
    final primeiro = DateTime(c.ano, m);
    final vazios = primeiro.weekday % 7; // domingo na 1ª coluna
    final total = DateTime(c.ano, m + 1, 0).day;
    final celulas = <pw.Widget>[
      for (final d in const ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
        pw.Center(child: texto(d, tam: 6.5, cor: _cinza, negrito: true)),
      for (var i = 0; i < vazios; i++) pw.SizedBox(),
      for (var d = 1; d <= total; d++)
        () {
          final l = legendas[c.dias[diaIso(DateTime(c.ano, m, d))]];
          return pw.Container(
            height: 13,
            margin: const pw.EdgeInsets.all(.5),
            alignment: pw.Alignment.center,
            color: l == null ? null : corPdf(l),
            child: texto(
              '$d',
              tam: 6.5,
              cor: l == null ? PdfColors.black : PdfColors.white,
            ),
          );
        }(),
    ];
    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _borda)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Expanded(
                child: texto(nomesMeses[m - 1], tam: 8, negrito: true),
              ),
              texto(
                '${letivosNoMes(c, legendas, m)} letivos',
                tam: 6.5,
                cor: _cinza,
              ),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.GridView(crossAxisCount: 7, children: celulas),
        ],
      ),
    );
  }

  pw.Widget periodos(String nome, List<PeriodoLetivo> ps) => pw.Table(
    border: pw.TableBorder.all(color: _borda),
    children: [
      for (final (i, p) in ps.indexed)
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: texto('${i + 1}º $nome'),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: texto('${fmtData(p.inicio)} a ${fmtData(p.fim)}'),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: texto(
                '${diasLetivos(c, legendas, p.inicio, p.fim)} dias letivos',
              ),
            ),
          ],
        ),
    ],
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 30),
      header: (_) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 6),
        margin: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _azul, width: 2)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  texto(c.nome, tam: 13, cor: _azul, negrito: true),
                  texto('$escola · ano letivo ${c.ano}', cor: _cinza),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                texto(c.status.rotulo, negrito: true),
                texto('Emitido em ${fmtData(emitidoEm)}', tam: 8, cor: _cinza),
              ],
            ),
          ],
        ),
      ),
      build: (_) => [
        pw.Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [
            for (final l in legendas.values)
              pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Container(width: 9, height: 9, color: corPdf(l)),
                  pw.SizedBox(width: 3),
                  texto('${l.abreviacao} — ${l.titulo}', tam: 7.5),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.GridView(
          crossAxisCount: 3,
          childAspectRatio: 1.02,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
          children: [for (var m = 1; m <= 12; m++) mes(m)],
        ),
        secao('Total: ${letivosNoAno(c, legendas)} dias letivos'),
        periodos('bimestre', c.bimestres),
        pw.SizedBox(height: 6),
        periodos('semestre', c.semestres),
        secao('Séries/anos vinculados'),
        texto(c.series.join(', ')),
        if (c.eventos.isNotEmpty) ...[
          secao('Reuniões, provas e eventos'),
          for (final e in [
            ...c.eventos,
          ]..sort((a, b) => a.data.compareTo(b.data)))
            texto('${fmtData(e.data)} — ${e.tipo.rotulo}: ${e.titulo}'),
        ],
        if (c.observacoes.trim().isNotEmpty) ...[
          secao('Observações'),
          texto(c.observacoes),
        ],
        secao('Tramitação'),
        if (c.historico.isEmpty)
          texto('Em elaboração pela unidade escolar.', cor: _cinza)
        else
          for (final p in c.historico)
            texto(
              '${p.status.rotulo} — ${p.usuario}, ${fmtData(p.quando)}'
              '${p.justificativa.isEmpty ? '' : ' · ${p.justificativa}'}',
            ),
      ],
    ),
  );
  return doc.save();
}
