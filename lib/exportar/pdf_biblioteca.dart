import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_relatorio.dart' show latin1;

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _cinza = PdfColor.fromInt(0xFF6B7280);

pw.Widget _t(String s, {double tam = 9, PdfColor? cor, bool negrito = false}) =>
    pw.Text(
      latin1(s),
      maxLines: 2,
      style: pw.TextStyle(
        fontSize: tam,
        color: cor,
        fontWeight: negrito ? pw.FontWeight.bold : null,
      ),
    );

/// Etiquetas de lombada/tombo com código de barras (879): 3 por linha.
/// [itens]: (tombo, título, chamada CDD, biblioteca).
Future<Uint8List> gerarPdfEtiquetas(
  List<(String, String, String, String)> itens,
) async {
  final doc = pw.Document(title: 'Etiquetas', author: 'EducaIN');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (_) => [
        pw.Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (tombo, titulo, cdd, bib) in itens)
              pw.Container(
                width: 175,
                height: 92,
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _cinza, width: .5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _t(bib, tam: 6, cor: _cinza),
                    _t(titulo, tam: 8, negrito: true),
                    _t('$cdd · tombo $tombo', tam: 7),
                    pw.Spacer(),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.code128(),
                      data: tombo,
                      width: 160,
                      height: 28,
                      textStyle: const pw.TextStyle(fontSize: 7),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

/// Carteirinhas de leitor (889, 891). [itens]: (código, nome, grupo).
Future<Uint8List> gerarPdfCarteirinhasLeitor(
  String orgao,
  List<(String, String, String)> itens,
) async {
  final doc = pw.Document(title: 'Carteirinhas', author: 'EducaIN');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => [
        pw.Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (id, nome, grupo) in itens)
              pw.Container(
                width: 250,
                height: 150,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _azul),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _t(orgao, tam: 7, cor: _azul, negrito: true),
                    _t(
                      'Bibliotecas escolares — carteirinha do leitor',
                      tam: 7,
                      cor: _cinza,
                    ),
                    pw.SizedBox(height: 6),
                    _t(nome, tam: 11, negrito: true),
                    _t(grupo, tam: 8),
                    pw.Spacer(),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.code128(),
                      data: id,
                      width: 200,
                      height: 34,
                      textStyle: const pw.TextStyle(fontSize: 7),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}
