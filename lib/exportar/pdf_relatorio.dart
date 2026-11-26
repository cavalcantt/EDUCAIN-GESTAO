// PDF resumido de um relatório: cabeçalho da Secretaria, texto explicando
// o relatório, os destaques em tópicos e a tabela (ou o documento).

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../dados/relatorios_gestao.dart';
import '../formato.dart';

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _azulClaro = PdfColor.fromInt(0xFFEFF4FF);
const _cinza = PdfColor.fromInt(0xFF6B7280);
const _borda = PdfColor.fromInt(0xFFE6E4DE);

/// A fonte padrão do PDF (Helvetica) só tem Latin-1: troca o resto.
String latin1(String s) {
  const trocas = {
    '—': '-',
    '–': '-',
    '…': '...',
    '‘': "'",
    '’': "'",
    '“': '"',
    '”': '"',
    '→': '->',
    '•': '-',
    '≥': '>=',
    '≤': '<=',
    ' ': ' ',
  };
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    b.write(trocas[c] ?? (r <= 0xFF ? c : '?'));
  }
  return b.toString();
}

Future<Uint8List> gerarPdfRelatorio({
  required Relatorio relatorio,
  required ResultadoRelatorio resultado,
  required String orgao,
  required DateTime emitidoEm,
  String? alvo,
  String? aviso,
  String? codigoValidacao,
  String urlValidacao = '',
}) async {
  final r = relatorio, res = resultado;
  final destaques = resumoDoRelatorio(r, res);
  // tabela larga vai deitada
  final deitado = res.colunas.length > 5;
  final doc = pw.Document(
    title: latin1(r.titulo),
    author: 'EducaIN',
    creator: 'EducaIN',
  );

  pw.Widget texto(
    String s, {
    double tam = 10,
    PdfColor? cor,
    bool negrito = false,
  }) => pw.Text(
    latin1(s),
    style: pw.TextStyle(
      fontSize: tam,
      color: cor,
      fontWeight: negrito ? pw.FontWeight.bold : null,
      lineSpacing: 2,
    ),
  );

  pw.Widget secao(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: texto(t.toUpperCase(), tam: 9, cor: _azul, negrito: true),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: deitado ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 36),
      header: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        margin: const pw.EdgeInsets.only(bottom: 10),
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
                  texto('EducaIN', tam: 14, cor: _azul, negrito: true),
                  texto(orgao, tam: 9, cor: _cinza),
                ],
              ),
            ),
            texto('Emitido em ${fmtData(emitidoEm)}', tam: 9, cor: _cinza),
          ],
        ),
      ),
      footer: (ctx) => pw.Row(
        children: [
          // QR de validação do documento (item 17)
          if (codigoValidacao != null) ...[
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: '$urlValidacao/validar-documento?c=$codigoValidacao',
              width: 38,
              height: 38,
            ),
            pw.SizedBox(width: 6),
            texto('Validação: $codigoValidacao', tam: 7.5, cor: _cinza),
            pw.SizedBox(width: 10),
          ],
          pw.Expanded(
            child: texto(aviso ?? 'Gerado pelo EducaIN', tam: 7.5, cor: _cinza),
          ),
          texto(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            tam: 8,
            cor: _cinza,
          ),
        ],
      ),
      build: (ctx) => [
        texto(r.titulo, tam: 18, negrito: true),
        pw.SizedBox(height: 3),
        texto(
          [
            if (alvo != null && alvo.isNotEmpty) alvo,
            r.fonte,
            r.periodicidade,
          ].join(' · '),
          tam: 9.5,
          cor: _cinza,
        ),
        secao('Sobre este relatório'),
        texto(r.descricao),
        if (destaques.isNotEmpty) ...[
          secao('Resumo'),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: const pw.BoxDecoration(
              color: _azulClaro,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                for (final d in destaques)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        texto('-  ', cor: _azul, negrito: true),
                        pw.Expanded(child: texto(d)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (res.ehDocumento) ...[
          secao('Documento'),
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borda),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: texto(res.documento!, tam: 10.5),
          ),
        ] else if (res.colunas.isNotEmpty) ...[
          secao('Dados'),
          pw.TableHelper.fromTextArray(
            headers: [for (final c in res.colunas) latin1(c)],
            data: [
              for (final l in res.linhas) [for (final c in l) latin1(c)],
              if (res.total != null) [for (final c in res.total!) latin1(c)],
            ],
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: _borda, width: .5),
              bottom: pw.BorderSide(color: _borda, width: .5),
            ),
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
            ),
            headerDecoration: const pw.BoxDecoration(color: _azul),
            headerAlignment: pw.Alignment.centerLeft,
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 5,
              vertical: 4,
            ),
            oddRowDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF7F7F4),
            ),
            textStyleBuilder: (i, _, linha) =>
                res.total != null && linha == res.linhas.length + 1
                ? pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)
                : null,
          ),
        ],
        if (res.observacao != null) ...[
          pw.SizedBox(height: 10),
          texto(res.observacao!, tam: 8.5, cor: _cinza),
        ],
      ],
    ),
  );
  return doc.save();
}
