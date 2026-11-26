import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../formato.dart';
import 'pdf_relatorio.dart' show latin1;

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _cinza = PdfColor.fromInt(0xFF6B7280);
const _borda = PdfColor.fromInt(0xFFE6E4DE);

/// Documento de uma página: cabeçalho do órgão, título, texto corrido,
/// tabela de campos (rótulo → valor) e linhas de assinatura. Serve pra
/// fichas, comprovantes e bilhetes do prontuário.
Future<Uint8List> gerarPdfDocumento({
  required String orgao,
  required String unidade,
  required String titulo,
  String texto = '',
  List<(String, String)> campos = const [],
  List<String> assinaturas = const [],
  required DateTime emitidoEm,
}) async {
  final doc = pw.Document(title: latin1(titulo), author: 'EducaIN');
  pw.Widget t(
    String s, {
    double tam = 10,
    PdfColor? cor,
    bool negrito = false,
  }) => pw.Text(
    latin1(s),
    style: pw.TextStyle(
      fontSize: tam,
      color: cor,
      lineSpacing: 3,
      fontWeight: negrito ? pw.FontWeight.bold : null,
    ),
  );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(48, 40, 48, 40),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: _azul, width: 2)),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      t(orgao, tam: 12, cor: _azul, negrito: true),
                      t(unidade, tam: 9, cor: _cinza),
                    ],
                  ),
                ),
                t('Emitido em ${fmtData(emitidoEm)}', tam: 8, cor: _cinza),
              ],
            ),
          ),
          pw.SizedBox(height: 24),
          pw.Center(child: t(titulo.toUpperCase(), tam: 14, negrito: true)),
          pw.SizedBox(height: 18),
          if (texto.isNotEmpty) ...[t(texto, tam: 11), pw.SizedBox(height: 14)],
          if (campos.isNotEmpty)
            pw.Table(
              border: pw.TableBorder.all(color: _borda),
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(3),
              },
              children: [
                for (final (r, v) in campos)
                  pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: t(r, tam: 9, cor: _cinza),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: t(v.isEmpty ? ' ' : v, tam: 9.5),
                      ),
                    ],
                  ),
              ],
            ),
          pw.Spacer(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              for (final a in assinaturas)
                pw.Column(
                  children: [
                    pw.Container(
                      width: 180,
                      height: .8,
                      color: PdfColors.black,
                    ),
                    pw.SizedBox(height: 4),
                    t(a, tam: 9),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 12),
        ],
      ),
    ),
  );
  return doc.save();
}
