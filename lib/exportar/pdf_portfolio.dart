import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../dados/portfolio_gestao.dart';
import '../formato.dart';
import 'pdf_relatorio.dart' show latin1;

const _azul = PdfColor.fromInt(0xFF1D4ED8);
const _cinza = PdfColor.fromInt(0xFF6B7280);
const _borda = PdfColor.fromInt(0xFFE6E4DE);
const _fundo = PdfColor.fromInt(0xFFF7F7F4);

/// Dados de fora do portfólio que o PDF precisa.
class DadosPdfPortfolio {
  const DadosPdfPortfolio({
    required this.orgao,
    required this.aluno,
    required this.nascimento,
    required this.turma,
    required this.professor,
    required this.escola,
    required this.endereco,
    required this.inep,
    required this.diretor,
    required this.campos,
  });
  final String orgao;
  final String aluno;
  final String nascimento;
  final String turma;
  final String professor;
  final String escola;
  final String endereco;
  final String inep;
  final String diretor;

  /// id do campo → nome.
  final Map<String, String> campos;
}

/// Capa, contracapa, os dois semestres na ordem pedagógica e as
/// assinaturas em página própria (387 a 393).
Future<Uint8List> gerarPdfPortfolio(Portfolio p, DadosPdfPortfolio d) async {
  final doc = pw.Document(
    title: latin1('Portfólio ${p.ano} — ${d.aluno}'),
    author: 'EducaIN',
  );
  pw.Widget t(
    String s, {
    double tam = 10,
    PdfColor? cor,
    bool negrito = false,
    pw.TextAlign? alinhar,
  }) => pw.Text(
    latin1(s),
    textAlign: alinhar,
    style: pw.TextStyle(
      fontSize: tam,
      color: cor,
      lineSpacing: 3,
      fontWeight: negrito ? pw.FontWeight.bold : null,
    ),
  );
  const margem = pw.EdgeInsets.fromLTRB(48, 40, 48, 40);

  // capa (392)
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: margem,
      build: (_) => pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          t(
            d.orgao,
            tam: 12,
            cor: _azul,
            negrito: true,
            alinhar: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 60),
          t('PORTFÓLIO PEDAGÓGICO', tam: 26, negrito: true),
          t('Educação infantil · ${p.ano}', tam: 14, cor: _cinza),
          pw.SizedBox(height: 50),
          t(d.aluno, tam: 20, negrito: true, alinhar: pw.TextAlign.center),
          pw.SizedBox(height: 8),
          t(
            '${d.turma} · série ${p.serie.sigla} (${p.serie.serieRede})',
            tam: 12,
          ),
          t('Nascimento: ${d.nascimento}', tam: 11, cor: _cinza),
          pw.SizedBox(height: 60),
          t(d.escola, tam: 12),
          t('Código ${p.codigo}', tam: 9, cor: _cinza),
        ],
      ),
    ),
  );

  // contracapa com dados institucionais (393)
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: margem,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          t('Unidade escolar', tam: 14, negrito: true, cor: _azul),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: _borda),
            columnWidths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(4),
            },
            children: [
              for (final (r, v) in [
                ('Órgão', d.orgao),
                ('Escola', d.escola),
                ('Endereço', d.endereco),
                ('Código Inep', d.inep),
                ('Direção', d.diretor),
                ('Docente', d.professor),
                ('Turma', d.turma),
                ('Ano letivo', '${p.ano}'),
              ])
                pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: t(r, tam: 9, cor: _cinza),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: t(v.isEmpty ? '-' : v, tam: 10),
                    ),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 24),
          t(
            'Este portfólio reúne registros do percurso da criança ao longo do ano: '
            'relatórios de desenvolvimento, campos de experiência trabalhados (BNCC), '
            'produções e fotografias de cada semestre.',
            tam: 10,
            cor: _cinza,
          ),
        ],
      ),
    ),
  );

  pw.Widget imagem(ImagemPortfolio i) => pw.Container(
    width: 150,
    margin: const pw.EdgeInsets.only(right: 10, bottom: 10),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          height: 110,
          width: 150,
          decoration: pw.BoxDecoration(
            color: _fundo,
            border: pw.Border.all(color: _borda),
          ),
          alignment: pw.Alignment.center,
          child: i.bytes == null
              ? t(i.tipo.rotulo, tam: 8, cor: _cinza)
              : pw.Image(pw.MemoryImage(i.bytes!), fit: pw.BoxFit.cover),
        ),
        pw.SizedBox(height: 3),
        t(i.legenda.isEmpty ? i.tipo.rotulo : i.legenda, tam: 8),
        if (i.hipotese != null)
          t('Hipótese: ${i.hipotese!.rotulo}', tam: 8, cor: _cinza),
      ],
    ),
  );

  for (final s in [1, 2]) {
    final x = p.semestre(s);
    final freq = x.diasLetivos == 0
        ? '-'
        : fmtPct((x.diasLetivos - x.faltas) / x.diasLetivos * 100);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: margem,
        header: (_) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: t(
            '${d.aluno} · Portfólio ${p.ano} · $sº semestre',
            tam: 8,
            cor: _cinza,
          ),
        ),
        build: (_) => [
          t('$sº semestre', tam: 16, negrito: true, cor: _azul),
          pw.SizedBox(height: 8),
          t(
            'Dias letivos: ${x.diasLetivos} · Faltas: ${x.faltas} · Frequência: $freq',
            tam: 10,
          ),
          pw.SizedBox(height: 10),
          t('Relatório do desenvolvimento', tam: 11, negrito: true),
          t(x.relatorio.isEmpty ? '-' : x.relatorio, tam: 10),
          pw.SizedBox(height: 12),
          t('Campos de experiência', tam: 11, negrito: true),
          for (final c in x.campos) t('• ${d.campos[c] ?? c}', tam: 10),
          for (final tipo in ordemImagens)
            if (x.doTipo(tipo).isNotEmpty) ...[
              pw.SizedBox(height: 12),
              t(
                tipo == TipoImagem.foto
                    ? 'Fotos do semestre'
                    : tipo == TipoImagem.producao
                    ? 'Produções da criança'
                    : tipo.rotulo,
                tam: 11,
                negrito: true,
              ),
              pw.SizedBox(height: 4),
              pw.Wrap(children: [for (final i in x.doTipo(tipo)) imagem(i)]),
            ],
        ],
      ),
    );
  }

  // assinaturas em página própria (391)
  final a = p.assinatura;
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: margem,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          t('Assinaturas', tam: 16, negrito: true, cor: _azul),
          pw.SizedBox(height: 40),
          for (final r in [
            d.professor,
            'Coordenação pedagógica',
            'Direção — ${d.diretor}',
          ])
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 40),
              child: pw.Column(
                children: [
                  pw.Container(width: 260, height: .8, color: PdfColors.black),
                  pw.SizedBox(height: 4),
                  t(r, tam: 9),
                ],
              ),
            ),
          pw.SizedBox(height: 10),
          t('Ciência do responsável', tam: 11, negrito: true),
          pw.SizedBox(height: 6),
          if (a == null)
            t('Aguardando a assinatura do responsável.', tam: 10, cor: _cinza)
          else
            t(
              'Assinado eletronicamente por ${a.nome} (documento ${a.documento}) em ${fmtData(a.em)} às ${a.em.hour.toString().padLeft(2, '0')}:${a.em.minute.toString().padLeft(2, '0')}. Comprovante ${a.comprovante}.',
              tam: 10,
            ),
        ],
      ),
    ),
  );
  return doc.save();
}
