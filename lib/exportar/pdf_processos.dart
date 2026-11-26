import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../dados/frequencia_gestao.dart';
import '../dados/processos_gestao.dart';
import '../formato.dart';
import 'pdf_relatorio.dart' show latin1;

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _cinza = PdfColor.fromInt(0xFF6B7280);

pw.Widget _t(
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

/// Certificados da rede (1179 a 1184): um por página em paisagem, com
/// conteúdo programático no verso quando houver.
Future<Uint8List> gerarPdfCertificados(
  String orgao,
  List<CertificadoRede> cs,
) async {
  final doc = pw.Document(title: 'Certificados', author: 'EducaIN');
  for (final c in cs) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(48),
        build: (_) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _azul, width: 3),
          ),
          padding: const pw.EdgeInsets.all(36),
          child: pw.Column(
            children: [
              _t(orgao, tam: 13, cor: _azul, negrito: true),
              pw.SizedBox(height: 28),
              _t('CERTIFICADO', tam: 30, negrito: true),
              pw.SizedBox(height: 28),
              _t(
                c.textoLivre.isNotEmpty
                    ? c.textoLivre
                    : 'Certificamos que ${c.nome}, RG ${c.rg}, CPF ${c.cpf}, '
                          'participou de "${c.titulo}", de ${c.mesInicio} a '
                          '${c.mesFim} de ${c.ano}, com carga horária de '
                          '${c.cargaHoraria} horas.',
                tam: 15,
              ),
              pw.Spacer(),
              _t(fmtData(c.data), tam: 11),
              pw.SizedBox(height: 36),
              pw.Container(width: 240, height: 0.8, color: _cinza),
              _t('Secretaria Municipal de Educação', tam: 10, cor: _cinza),
              _t('Código ${c.id}', tam: 8, cor: _cinza),
            ],
          ),
        ),
      ),
    );
    if (c.verso.isNotEmpty) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(48),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _t('Conteúdo programático', tam: 16, negrito: true),
              pw.SizedBox(height: 14),
              _t(c.verso, tam: 12),
            ],
          ),
        ),
      );
    }
  }
  return doc.save();
}

/// Carteirinhas dos não docentes com o CPF em código de barras (664).
Future<Uint8List> gerarPdfCarteirinhas(
  String orgao,
  String unidade,
  List<Servidor> ss, {
  Map<String, Uint8List> fotos = const {},
}) async {
  final doc = pw.Document(title: 'Carteirinhas', author: 'EducaIN');
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => pw.Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final s in ss)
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
                  _t(unidade, tam: 7, cor: _cinza),
                  pw.SizedBox(height: 6),
                  pw.Row(
                    children: [
                      if (fotos[s.id] case final f?) ...[
                        pw.Image(
                          pw.MemoryImage(f),
                          width: 34,
                          height: 42,
                          fit: pw.BoxFit.cover,
                        ),
                        pw.SizedBox(width: 6),
                      ],
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _t(s.nome, tam: 11, negrito: true),
                            _t(s.situacao, tam: 7, cor: _cinza),
                          ],
                        ),
                      ),
                    ],
                  ),
                  _t('${s.cargo} · matrícula ${s.matricula}', tam: 8),
                  pw.Spacer(),
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.code128(),
                    data: s.cpf.replaceAll(RegExp(r'\D'), '').isEmpty
                        ? s.matricula
                        : s.cpf.replaceAll(RegExp(r'\D'), ''),
                    width: 200,
                    height: 34,
                    textStyle: const pw.TextStyle(fontSize: 7),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
  return doc.save();
}

/// Histórico escolar de conclusão ou de transferência (617, 619, 620).
Future<Uint8List> gerarPdfHistorico({
  required String orgao,
  required String unidade,
  required String aluno,
  required String ra,
  required bool transferencia,
  required List<LinhaHistorico> linhas,
}) async {
  final disciplinas = {for (final l in linhas) ...l.notas.keys}.toList()
    ..sort();
  final doc = pw.Document(title: 'Histórico escolar', author: 'EducaIN');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => [
        _t(orgao, tam: 12, cor: _azul, negrito: true),
        _t(unidade, tam: 9, cor: _cinza),
        pw.SizedBox(height: 10),
        _t(
          transferencia
              ? 'HISTÓRICO ESCOLAR — TRANSFERÊNCIA'
              : 'HISTÓRICO ESCOLAR — CONCLUSÃO',
          tam: 14,
          negrito: true,
        ),
        _t('Aluno(a): $aluno · RA: ${ra.isEmpty ? '—' : ra}', tam: 10),
        pw.SizedBox(height: 10),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
          ),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headers: [
            'Ano',
            'Série',
            'Escola',
            for (final d in disciplinas) latin1(d),
            'Resultado',
          ],
          data: [
            for (final l in linhas)
              [
                '${l.ano}',
                latin1(l.serie),
                latin1('${l.escola}${l.foraDaRede ? ' *' : ''}'),
                for (final d in disciplinas)
                  l.notas[d] == null ? '—' : fmtDec(l.notas[d]!),
                latin1(l.resultado),
              ],
          ],
        ),
        pw.SizedBox(height: 8),
        _t('* Estudos realizados fora da rede municipal.', tam: 8, cor: _cinza),
        pw.SizedBox(height: 40),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            for (final a in ['Secretário(a) escolar', 'Diretor(a)'])
              pw.Column(
                children: [
                  pw.Container(width: 180, height: 0.8, color: _cinza),
                  _t(a, tam: 9),
                ],
              ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}
