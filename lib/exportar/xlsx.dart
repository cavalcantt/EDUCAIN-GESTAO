// Planilha .xlsx mínima (um zip de XML), sem dependência de pacote de
// Excel: título, cabeçalho em negrito, valores em reais e porcentagens
// viram números de verdade (dá pra somar e filtrar no Excel).

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

String _xml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// A, B… Z, AA…
String _coluna(int i) {
  var n = i + 1;
  var s = '';
  while (n > 0) {
    final r = (n - 1) % 26;
    s = String.fromCharCode(65 + r) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

// estilos (styles.xml): 0 normal · 1 título · 2 cabeçalho · 3 reais ·
// 4 porcentagem · 5 número · 6 total (negrito)
const _estiloReais = 3, _estiloPct = 4, _estiloNumero = 5;

/// Célula: texto ou número (reconhece "R$ 1.234,56", "91,2%" e "2.875").
String _celula(String ref, String v, {int? estilo}) {
  final t = v.trim();
  double? n;
  var e = estilo ?? 0;
  double? br(String x) =>
      double.tryParse(x.replaceAll('.', '').replaceAll(',', '.'));
  if (RegExp(r'^R\$ ?-?[\d.]+(,\d+)?$').hasMatch(t)) {
    n = br(t.replaceFirst(RegExp(r'^R\$ ?'), ''));
    e = estilo == 6 ? 6 : _estiloReais;
  } else if (RegExp(r'^-?[\d.]+(,\d+)?%$').hasMatch(t)) {
    final p = br(t.substring(0, t.length - 1));
    n = p == null ? null : p / 100;
    e = estilo == 6 ? 6 : _estiloPct;
  } else if (RegExp(r'^-?\d{1,3}(\.\d{3})*(,\d+)?$').hasMatch(t) ||
      RegExp(r'^-?\d+(,\d+)?$').hasMatch(t)) {
    n = br(t);
    e = estilo ?? _estiloNumero;
  }
  if (n != null) return '<c r="$ref" s="$e"><v>$n</v></c>';
  if (t.isEmpty) return '<c r="$ref" s="$e"/>';
  return '<c r="$ref" s="$e" t="inlineStr"><is><t xml:space="preserve">'
      '${_xml(t)}</t></is></c>';
}

Uint8List gerarXlsx({
  required String titulo,
  required String subtitulo,
  required List<String> colunas,
  required List<List<String>> linhas,
  List<String>? total,
  String aba = 'Relatório',
}) {
  final rows = StringBuffer();
  var r = 1;
  void linha(List<String> valores, {int? estilo}) {
    rows.write('<row r="$r">');
    for (var i = 0; i < valores.length; i++) {
      rows.write(_celula('${_coluna(i)}$r', valores[i], estilo: estilo));
    }
    rows.write('</row>');
    r++;
  }

  rows.write(
    '<row r="1"><c r="A1" s="1" t="inlineStr"><is><t>${_xml(titulo)}</t>'
    '</is></c></row>',
  );
  rows.write(
    '<row r="2"><c r="A2" t="inlineStr"><is><t>${_xml(subtitulo)}</t>'
    '</is></c></row>',
  );
  r = 4;
  final cabecalho = r;
  // o cabeçalho é sempre texto, mesmo que pareça número
  rows.write('<row r="$r">');
  for (var i = 0; i < colunas.length; i++) {
    rows.write(
      '<c r="${_coluna(i)}$r" s="2" t="inlineStr"><is><t>'
      '${_xml(colunas[i])}</t></is></c>',
    );
  }
  rows.write('</row>');
  r++;
  for (final l in linhas) {
    linha(l);
  }
  if (total != null) linha(total, estilo: 6);

  // largura pela maior célula de cada coluna
  final larguras = [
    for (var i = 0; i < colunas.length; i++)
      [
            colunas[i].length,
            for (final l in linhas)
              if (i < l.length) l[i].length,
          ].reduce((a, b) => a > b ? a : b).clamp(8, 60) +
          2,
  ];
  final cols = StringBuffer('<cols>');
  for (var i = 0; i < larguras.length; i++) {
    cols.write(
      '<col min="${i + 1}" max="${i + 1}" width="${larguras[i]}" '
      'customWidth="1"/>',
    );
  }
  cols.write('</cols>');

  final ultima = colunas.isEmpty ? 'A' : _coluna(colunas.length - 1);
  final sheet =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetViews><sheetView workbookViewId="0"><pane ySplit="$cabecalho" '
      'topLeftCell="A${cabecalho + 1}" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews>'
      '$cols<sheetData>$rows</sheetData>'
      '<autoFilter ref="A$cabecalho:$ultima${r - 1}"/>'
      '</worksheet>';

  final nomeAba = _xml(aba.replaceAll(RegExp(r'[\\/?*\[\]:]'), ' ').trim())
      .characters31();

  const tipos =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';
  const rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';
  final workbook =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="$nomeAba" sheetId="1" r:id="rId1"/></sheets>'
      '<definedNames><definedName name="_xlnm._FilterDatabase" localSheetId="0" '
      'hidden="1">\'$nomeAba\'!\$A\$$cabecalho:\$$ultima\$${r - 1}'
      '</definedName></definedNames>'
      '</workbook>';
  const workbookRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';
  const styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<numFmts count="2">'
      '<numFmt numFmtId="164" formatCode="&quot;R\$&quot; #,##0.00"/>'
      '<numFmt numFmtId="165" formatCode="0.0%"/>'
      '</numFmts>'
      '<fonts count="3">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
      '<font><b/><sz val="14"/><color rgb="FF1D4ED8"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="3">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FF2563EB"/></patternFill></fill>'
      '</fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="7">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
      '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '<xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '</cellXfs>'
      '</styleSheet>';

  final zip = Archive()
    ..add(ArchiveFile.bytes('[Content_Types].xml', utf8.encode(tipos)))
    ..add(ArchiveFile.bytes('_rels/.rels', utf8.encode(rels)))
    ..add(ArchiveFile.bytes('xl/workbook.xml', utf8.encode(workbook)))
    ..add(
      ArchiveFile.bytes(
        'xl/_rels/workbook.xml.rels',
        utf8.encode(workbookRels),
      ),
    )
    ..add(ArchiveFile.bytes('xl/styles.xml', utf8.encode(styles)))
    ..add(ArchiveFile.bytes('xl/worksheets/sheet1.xml', utf8.encode(sheet)));
  return Uint8List.fromList(ZipEncoder().encodeBytes(zip));
}

extension on String {
  /// O Excel aceita no máximo 31 caracteres no nome da aba.
  String characters31() => length > 31 ? substring(0, 31) : this;
}
