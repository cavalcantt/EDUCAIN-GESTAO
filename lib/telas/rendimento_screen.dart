import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart';
import '../dados/diario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/rendimento_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_relatorio.dart' show latin1;
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

pw.Widget _t(String s, {double tam = 9, bool negrito = false}) => pw.Text(
  latin1(s),
  style: pw.TextStyle(
    fontSize: tam,
    fontWeight: negrito ? pw.FontWeight.bold : null,
  ),
);

pw.Widget _tab(List<String> cab, List<List<String>> l, {double tam = 8}) =>
    pw.TableHelper.fromTextArray(
      headers: [for (final c in cab) latin1(c)],
      data: [
        for (final x in l) [for (final v in x) latin1(v)],
      ],
      headerStyle: pw.TextStyle(fontSize: tam, fontWeight: pw.FontWeight.bold),
      cellStyle: pw.TextStyle(fontSize: tam),
      cellAlignment: pw.Alignment.center,
      border: pw.TableBorder.all(width: .5),
    );

class RendimentoScreen extends ConsumerStatefulWidget {
  const RendimentoScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<RendimentoScreen> createState() => _RendimentoState();
}

class _RendimentoState extends ConsumerState<RendimentoScreen> {
  String? _turma;
  var _bim = 1;
  final _ocultas = <String>{};
  late final int _ano = ref.read(hojeGestaoProvider).year;

  static const abas = [
    ('lancamento', 'Rendimento', Icons.grading_outlined),
    ('ata', 'Ata do conselho', Icons.groups_2_outlined),
    ('analise', 'Análise', Icons.insights_outlined),
    ('hipoteses', 'Hipóteses de escrita', Icons.spellcheck_rounded),
    ('quadro', 'Quadro estatístico', Icons.table_rows_outlined),
    ('dependencias', 'Dependências', Icons.assignment_late_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final turmas = [
      for (final t
          in u.ehProfessor
              ? ref.watch(turmasDoDiarioProvider)
              : ref.watch(turmasProvider))
        if (t.etapa == Etapa.anosIniciais ||
            t.etapa == Etapa.anosFinais ||
            t.etapa == Etapa.eja)
          t,
    ];
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    if (turmas.isEmpty) {
      return const PaginaGestao(
        titulo: 'Rendimento escolar',
        children: [
          VazioGestao(
            titulo: 'Nenhuma turma do ensino fundamental',
            icone: Icons.grading_outlined,
          ),
        ],
      );
    }
    final t = turmas.firstWhere(
      (x) => x.id == _turma,
      orElse: () => turmas.firstWhere(
        (x) => x.id == 't-01-5a',
        orElse: () => turmas.first,
      ),
    );
    return PaginaGestao(
      titulo: 'Rendimento escolar',
      subtitulo: 'Consolidação do diário de classe por turma e bimestre',
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, x) in abas.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(x.$3, size: 18),
                    label: Text(x.$2),
                    selected: i == atual,
                    onSelected: (_) =>
                        context.replace('/rendimento?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: t.id,
                decoration: const InputDecoration(labelText: 'Turma'),
                items: [
                  for (final x in turmas)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(
                        '${x.nome} · ${escolaPorId(ref.read(escolasRedeProvider), x.escolaId)?.nome ?? ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _turma = v),
              ),
            ),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _ano,
                decoration: const InputDecoration(labelText: 'Ano letivo'),
                items: [DropdownMenuItem(value: _ano, child: Text('$_ano'))],
                onChanged: (_) {},
              ),
            ),
            SizedBox(
              width: 170,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _bim,
                decoration: const InputDecoration(labelText: 'Período'),
                items: [
                  for (final p in const [1, 2, 3, 4, 5, 6, 0])
                    DropdownMenuItem(value: p, child: Text(_rotPeriodo(p))),
                ],
                onChanged: (v) => setState(() => _bim = v ?? _bim),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'ata' => _Ata(t: t, bim: _bim.clamp(1, 4)),
          'analise' => _Analise(t: t),
          'hipoteses' => _Hipoteses(t: t),
          'quadro' => _Quadro(t: t, ano: _ano),
          'dependencias' => _Dependencias(t: t, ano: _ano),
          _ => _Lancamento(
            t: t,
            periodo: _bim,
            ocultas: _ocultas,
            alternar: (d) => setState(
              () => _ocultas.contains(d) ? _ocultas.remove(d) : _ocultas.add(d),
            ),
          ),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Bimestres do período: 1–4, 5 = 1º semestre, 6 = 2º semestre, 0 = final.
List<int> _bimestres(int p) => switch (p) {
  0 => const [1, 2, 3, 4],
  5 => const [1, 2],
  6 => const [3, 4],
  _ => [p],
};

double? notaPeriodo(
  DiarioDados d,
  String turma,
  String disc,
  String aluno,
  int periodo,
) {
  final ms = [
    for (final b in _bimestres(periodo))
      ?mediaBimestre(d, turma, disc, b, aluno),
  ];
  return ms.isEmpty ? null : ms.reduce((a, b) => a + b) / ms.length;
}

CalendarioEscolar _cal(WidgetRef ref, String escolaId) {
  final cs = ref.read(calendariosRedeProvider);
  return cs.where((c) => c.escolaId == escolaId).firstOrNull ??
      calendarioModelo(id: 'm', escolaId: escolaId);
}

int faltasPeriodo(
  WidgetRef ref,
  DiarioDados d,
  TurmaEscolar t,
  String aluno,
  int periodo,
) {
  final cal = _cal(ref, t.escolaId);
  var n = 0;
  for (final b in _bimestres(periodo)) {
    if (b - 1 < cal.bimestres.length) {
      n += faltasNoPeriodo(
        d,
        t.id,
        aluno,
        cal.bimestres[b - 1].inicio,
        cal.bimestres[b - 1].fim,
      );
    }
  }
  return n;
}

String _rotPeriodo(int p) => switch (p) {
  0 => 'Final',
  5 => '1º semestre',
  6 => '2º semestre',
  _ => '$pº bimestre',
};

// ── lançamento e documentos (622, 623, 625, 627, 628) ────────────────────

class _Lancamento extends ConsumerWidget {
  const _Lancamento({
    required this.t,
    required this.periodo,
    required this.ocultas,
    required this.alternar,
  });
  final TurmaEscolar t;
  final int periodo;
  final Set<String> ocultas;
  final ValueChanged<String> alternar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diarioProvider);
    final alunos = ref.watch(listaDaTurmaProvider(t.id));
    final disciplinas = ({
      for (final av in d.avaliacoes)
        if (av.turmaId == t.id) av.disciplina,
    }.toList()..sort());
    final visiveis = [
      for (final x in disciplinas)
        if (!ocultas.contains(x)) x,
    ];
    final escola = escolaPorId(ref.watch(escolasRedeProvider), t.escolaId);
    final salas = ref.watch(dependenciasProvider);
    final sala = salas.where((s) => s.id == t.dependenciaId).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: '${t.nome} · ${_rotPeriodo(periodo)}',
          subtitulo:
              'Série ${t.nome.replaceAll(RegExp(r'\s+[A-Z]$'), '')} · ${t.turno}${t.horaEntrada.isEmpty ? '' : ' (${t.horaEntrada}–${t.horaSaida})'} · nº ${t.codigoCadastro.isEmpty ? t.id : t.codigoCadastro} · ${sala == null ? 'sem dependência' : 'dependência ${sala.nome}'} · ${alunos.length} matriculados · ${escola?.nome ?? ''}',
          icone: Icons.class_rounded,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton(
                onPressed: () => _boletins(ref, d, alunos, disciplinas),
                child: const Text('Boletins (PDF)'),
              ),
              OutlinedButton(
                onPressed: () => _controle(ref, d, alunos, disciplinas),
                child: const Text('Registro de rendimento (PDF)'),
              ),
              const Text('Disciplinas: '),
              for (final x in disciplinas)
                FilterChip(
                  label: Text(x),
                  selected: !ocultas.contains(x),
                  onSelected: (_) => alternar(x),
                ),
              TextButton(
                onPressed: () => context.go('/diario/${t.id}'),
                child: const Text('Lançar no diário'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (disciplinas.isEmpty)
          const VazioGestao(
            titulo: 'O diário desta turma ainda não tem avaliações',
            icone: Icons.grading_outlined,
          )
        else
          CardGestao(
            padding: const EdgeInsets.all(8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                headingRowHeight: 34,
                dataRowMinHeight: 28,
                dataRowMaxHeight: 34,
                columns: [
                  const DataColumn(label: Text('Nº')),
                  const DataColumn(label: Text('Aluno')),
                  for (final x in visiveis)
                    DataColumn(label: Text(x), numeric: true),
                  const DataColumn(label: Text('Faltas'), numeric: true),
                ],
                rows: [
                  for (final (i, a) in alunos.indexed)
                    DataRow(
                      cells: [
                        DataCell(Text('${i + 1}')),
                        DataCell(Text(a.nome)),
                        for (final x in visiveis)
                          () {
                            final n = notaPeriodo(d, t.id, x, a.id, periodo);
                            return DataCell(
                              Text(
                                n == null ? '—' : fmtDec(n),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: n != null && n < 5
                                      ? CorGestao.danger
                                      : null,
                                ),
                              ),
                            );
                          }(),
                        DataCell(
                          Text('${faltasPeriodo(ref, d, t, a.id, periodo)}'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Boletim de cada aluno (627).
  Future<void> _boletins(
    WidgetRef ref,
    DiarioDados d,
    List<AlunoEscolar> alunos,
    List<String> discs,
  ) async {
    final escola =
        escolaPorId(ref.read(escolasRedeProvider), t.escolaId)?.nome ?? '';
    final doc = pw.Document(title: 'Boletins', author: 'EducaIN');
    for (final (i, a) in alunos.indexed) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _t(orgaoEducacao, negrito: true),
              _t(escola, tam: 10),
              pw.SizedBox(height: 8),
              _t('BOLETIM ESCOLAR', tam: 14, negrito: true),
              _t(
                '${a.nome} · nº ${i + 1} · ${t.nome} · RA ${a.ra.isEmpty ? a.matricula : a.ra}${a.ra.isEmpty ? '' : '-SP'}',
              ),
              pw.SizedBox(height: 10),
              _tab(
                [
                  'Disciplina',
                  '1º bim',
                  'F',
                  '2º bim',
                  'F',
                  '3º bim',
                  'F',
                  '4º bim',
                  'F',
                  'Final',
                ],
                [
                  for (final x in discs)
                    [
                      x,
                      for (var b = 1; b <= 4; b++) ...[
                        notaPeriodo(d, t.id, x, a.id, b) == null
                            ? '-'
                            : fmtDec(notaPeriodo(d, t.id, x, a.id, b)!),
                        '${faltasPeriodo(ref, d, t, a.id, b)}',
                      ],
                      notaPeriodo(d, t.id, x, a.id, 0) == null
                          ? '-'
                          : fmtDec(notaPeriodo(d, t.id, x, a.id, 0)!),
                    ],
                ],
              ),
              pw.SizedBox(height: 8),
              _t(
                'F = ausências no bimestre (registro diário do professor).',
                tam: 8,
              ),
            ],
          ),
        ),
      );
    }
    baixarArquivo(await doc.save(), 'boletins-${t.id}.pdf', 'application/pdf');
  }

  /// Registro e controle do rendimento (628).
  Future<void> _controle(
    WidgetRef ref,
    DiarioDados d,
    List<AlunoEscolar> alunos,
    List<String> discs,
  ) async {
    final doc = pw.Document(title: 'Registro de rendimento', author: 'EducaIN');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _t(orgaoEducacao, negrito: true),
            _t(
              'REGISTRO E CONTROLE DE RENDIMENTO ESCOLAR · ${t.etapa.nome} · ${t.nome} · ${_rotPeriodo(periodo)} · ${DateTime.now().year}',
              tam: 10,
              negrito: true,
            ),
            pw.SizedBox(height: 6),
          ],
        ),
        build: (_) => [
          _tab(
            [
              'Nº',
              'Aluno',
              for (final x in discs) ...[x, 'F'],
            ],
            [
              for (final (i, a) in alunos.indexed)
                [
                  '${i + 1}',
                  a.nome,
                  for (final x in discs) ...[
                    notaPeriodo(d, t.id, x, a.id, periodo) == null
                        ? '-'
                        : fmtDec(notaPeriodo(d, t.id, x, a.id, periodo)!),
                    '${faltasPeriodo(ref, d, t, a.id, periodo)}',
                  ],
                ],
            ],
            tam: 7,
          ),
        ],
      ),
    );
    baixarArquivo(
      await doc.save(),
      'registro-rendimento-${t.id}.pdf',
      'application/pdf',
    );
  }
}

// ── ata do conselho (626, 629) ───────────────────────────────────────────

class _Ata extends ConsumerStatefulWidget {
  const _Ata({required this.t, required this.bim});
  final TurmaEscolar t;
  final int bim;

  @override
  ConsumerState<_Ata> createState() => _AtaState();
}

class _AtaState extends ConsumerState<_Ata> {
  String? _disc;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(diarioProvider);
    final discs = ({
      for (final av in d.avaliacoes)
        if (av.turmaId == widget.t.id) av.disciplina,
    }.toList()..sort());
    if (discs.isEmpty) {
      return const VazioGestao(
        titulo: 'Sem disciplinas lançadas no diário',
        icone: Icons.groups_2_outlined,
      );
    }
    final disc = _disc ?? discs.first;
    final chave = '${widget.t.id}|$disc|${widget.bim}';
    final f = d.fechamentos[chave] ?? const FechamentoBimestre();
    final c = {
      'desempenho': TextEditingController(text: f.desempenho),
      'causas': TextEditingController(text: f.causas),
      'proposta': TextEditingController(text: f.proposta),
      'observacao': TextEditingController(text: f.observacao),
      'dadas': TextEditingController(text: '${f.aulasDadas}'),
      'previstas': TextEditingController(text: '${f.aulasPrevistas}'),
    };
    final compensacoes = [
      for (final MapEntry(key: k, value: v) in d.compensacoes.entries)
        if (k.startsWith('${widget.t.id}|$disc|${widget.bim}|') && v > 0)
          (k.split('|').last, v),
    ];
    final alunos = {
      for (final a in ref.watch(alunosRedeProvider)) a.id: a.nome,
    };
    return CardGestao(
      key: ValueKey(chave),
      titulo: 'Ata do conselho — $disc · ${widget.bim}º bimestre',
      subtitulo: f.digitadoEm == null
          ? 'Não digitada'
          : 'Digitada em ${fmtData(f.digitadoEm!)}',
      icone: Icons.groups_2_rounded,
      acao: TextButton(
        onPressed: () => _pdf(f, disc, compensacoes, alunos),
        child: const Text('PDF'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: disc,
            decoration: const InputDecoration(labelText: 'Disciplina'),
            items: [
              for (final x in discs) DropdownMenuItem(value: x, child: Text(x)),
            ],
            onChanged: (v) => setState(() => _disc = v),
          ),
          TextField(
            controller: c['desempenho'],
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: 'Desempenho da classe',
            ),
          ),
          TextField(
            controller: c['causas'],
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: 'Causas do aproveitamento insuficiente',
            ),
          ),
          TextField(
            controller: c['proposta'],
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Proposta de solução'),
          ),
          TextField(
            controller: c['observacao'],
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Observação'),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: c['dadas'],
                  decoration: const InputDecoration(labelText: 'Aulas dadas'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: c['previstas'],
                  decoration: const InputDecoration(
                    labelText: 'Aulas previstas',
                  ),
                ),
              ),
            ],
          ),
          Text(
            'Compensação de ausências: ${compensacoes.isEmpty ? 'nenhuma' : compensacoes.map((x) => '${alunos[x.$1] ?? x.$1} (${x.$2})').join(', ')}',
            style: const TextStyle(
              fontSize: 12.5,
              color: CorGestao.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () {
                ref
                    .read(diarioProvider.notifier)
                    .fechamento(
                      chave,
                      FechamentoBimestre(
                        aulasDadas: int.tryParse(c['dadas']!.text) ?? 0,
                        aulasPrevistas: int.tryParse(c['previstas']!.text) ?? 0,
                        desempenho: c['desempenho']!.text.trim(),
                        causas: c['causas']!.text.trim(),
                        proposta: c['proposta']!.text.trim(),
                        observacao: c['observacao']!.text.trim(),
                        digitadoEm: DateTime.now(),
                      ),
                    );
                _avisar(context, 'Ata salva');
              },
              child: const Text('Salvar ata'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pdf(
    FechamentoBimestre f,
    String disc,
    List<(String, int)> comp,
    Map<String, String> alunos,
  ) async {
    final escola =
        escolaPorId(ref.read(escolasRedeProvider), widget.t.escolaId)?.nome ??
        '';
    final doc = pw.Document(title: 'Ata do conselho', author: 'EducaIN');
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _t(orgaoEducacao, negrito: true),
            _t(escola, tam: 10),
            pw.SizedBox(height: 8),
            _t(
              'ATA DE REUNIÃO DO CONSELHO DE CLASSE/CICLO',
              tam: 13,
              negrito: true,
            ),
            _t(
              '${widget.t.etapa.nome} · ${widget.t.nome} · $disc · ${widget.bim}º bimestre · ${f.digitadoEm == null ? '__/__/____' : fmtData(f.digitadoEm!)}',
            ),
            pw.SizedBox(height: 10),
            for (final (r, v) in [
              ('Desempenho da classe', f.desempenho),
              ('Causas do aproveitamento insuficiente', f.causas),
              ('Proposta de solução', f.proposta),
              (
                'Compensação de ausências',
                comp.map((x) => '${alunos[x.$1] ?? x.$1} (${x.$2})').join(', '),
              ),
              ('Observação', f.observacao),
            ]) ...[
              _t(r, negrito: true),
              pw.Container(
                width: double.infinity,
                height: 50,
                padding: const pw.EdgeInsets.all(4),
                decoration: pw.BoxDecoration(border: pw.Border.all(width: .5)),
                child: _t(v),
              ),
              pw.SizedBox(height: 6),
            ],
            _t(
              'Aulas dadas: ${f.aulasDadas} · aulas previstas: ${f.aulasPrevistas}',
            ),
            pw.Spacer(),
            _t(
              'Assinaturas dos professores e da coordenação: ______________________________________',
            ),
          ],
        ),
      ),
    );
    baixarArquivo(
      await doc.save(),
      'ata-conselho-${widget.t.id}-${widget.bim}.pdf',
      'application/pdf',
    );
  }
}

// ── análise por bimestre (630) ───────────────────────────────────────────

class _Analise extends ConsumerWidget {
  const _Analise({required this.t});
  final TurmaEscolar t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diarioProvider);
    final alunos = ref.watch(listaDaTurmaProvider(t.id));
    final discs = ({
      for (final av in d.avaliacoes)
        if (av.turmaId == t.id) av.disciplina,
    }.toList()..sort());
    if (discs.isEmpty) {
      return const VazioGestao(
        titulo: 'Sem avaliações no diário',
        icone: Icons.insights_outlined,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final disc in discs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CardGestao(
              titulo: disc,
              subtitulo:
                  'Docente: ${t.professorRegente} · avaliações por bimestre: ${[for (var b = 1; b <= 4; b++) '$bº ${d.avaliacoes.where((a) => a.turmaId == t.id && a.disciplina == disc && a.bimestre == b).length}'].join(' · ')}',
              icone: Icons.bar_chart_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var b = 1; b <= 4; b++)
                    if (alunos.any(
                      (a) => mediaBimestre(d, t.id, disc, b, a.id) != null,
                    )) ...[
                      Text(
                        '$bº bimestre',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      BarrasHorizontais(
                        maximo: alunos.length.toDouble(),
                        itens: [
                          for (final f in faixasMencao)
                            () {
                              final q = alunos.where((a) {
                                final m = mediaBimestre(d, t.id, disc, b, a.id);
                                return m != null && faixaDe(m) == f.$3;
                              }).length;
                              return ItemBarra(
                                f.$3,
                                q.toDouble(),
                                texto: '$q',
                                cor: f.$1 < 5
                                    ? CorGestao.danger
                                    : f.$1 < 7
                                    ? CorGestao.warning
                                    : CorGestao.success,
                              );
                            }(),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  () {
                    final quedas = [
                      for (final a in alunos)
                        for (var b = 2; b <= 4; b++)
                          if ((
                                mediaBimestre(d, t.id, disc, b - 1, a.id),
                                mediaBimestre(d, t.id, disc, b, a.id),
                              )
                              case (final x?, final y?))
                            if (x - y >= 1.5)
                              '${a.nome}: ${fmtDec(x)} → ${fmtDec(y)} (${b - 1}º→$bº)',
                    ];
                    return Text(
                      quedas.isEmpty
                          ? 'Nenhuma queda relevante entre bimestres.'
                          : 'Alterações de rendimento:\n${quedas.join('\n')}',
                      style: TextStyle(
                        color: quedas.isEmpty
                            ? CorGestao.textSecondary
                            : CorGestao.danger,
                      ),
                    );
                  }(),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── hipóteses de escrita (631 a 633) ─────────────────────────────────────

class _Hipoteses extends ConsumerWidget {
  const _Hipoteses({required this.t});
  final TurmaEscolar t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diarioProvider);
    final alunos = ref.watch(listaDaTurmaProvider(t.id));
    final todos = {for (final a in ref.watch(alunosRedeProvider)) a.id: a};
    Map<HipoteseEscrita, int> contar(Iterable<String> ids) {
      final m = {for (final h in HipoteseEscrita.values) h: 0};
      for (final id in ids) {
        final hs = d.hipoteses[id];
        if (hs == null || hs.isEmpty) continue;
        final ult = hs[hs.keys.reduce((a, b) => a > b ? a : b)]!;
        m[ult] = m[ult]! + 1;
      }
      return m;
    }

    Widget grafico(String titulo, Map<HipoteseEscrita, int> m) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardGestao(
        titulo: titulo,
        subtitulo:
            '${m.values.fold(0, (a, b) => a + b)} criança(s) com sondagem · última sondagem de cada uma',
        icone: Icons.pie_chart_outline_rounded,
        child: BarrasHorizontais(
          itens: [
            for (final MapEntry(key: h, value: q) in m.entries)
              ItemBarra(
                h.rotulo,
                q.toDouble(),
                texto: '$q',
                cor: h.index < 2
                    ? CorGestao.danger
                    : h.index < 4
                    ? CorGestao.warning
                    : CorGestao.success,
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Mapa da turma ${t.nome}',
          subtitulo: 'Sondagens registradas no diário (Ferreiro e Teberosky)',
          icone: Icons.grid_view_rounded,
          padding: const EdgeInsets.all(8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                const DataColumn(label: Text('Aluno')),
                for (var b = 1; b <= 4; b++)
                  DataColumn(label: Text('$bª sondagem')),
              ],
              rows: [
                for (final a in alunos)
                  DataRow(
                    cells: [
                      DataCell(Text(a.nome)),
                      for (var b = 1; b <= 4; b++)
                        DataCell(Text(d.hipoteses[a.id]?[b]?.rotulo ?? '—')),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        grafico('Turma', contar(alunos.map((a) => a.id))),
        grafico(
          'Unidade escolar',
          contar(
            d.hipoteses.keys.where((id) => todos[id]?.escolaId == t.escolaId),
          ),
        ),
        grafico('Rede', contar(d.hipoteses.keys)),
      ],
    );
  }
}

// ── quadro estatístico e exportação ao histórico (635, 636) ──────────────

class _Quadro extends ConsumerWidget {
  const _Quadro({required this.t, required this.ano});
  final TurmaEscolar t;
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = quadroEstatistico(
      t: t,
      matriculas: ref.watch(matriculasRedeProvider),
      remanejamentos: ref.watch(remanejamentosProvider),
      d: ref.watch(diarioProvider),
      inicioAno: DateTime(ano, 2),
    );
    final exportados = ref
        .watch(rendimentoProvider)
        .historico
        .where(
          (h) =>
              h.ano == ano &&
              ref
                  .read(listaDaTurmaProvider(t.id))
                  .any((a) => a.id == h.alunoId),
        )
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Quadro estatístico — ${t.nome}',
          icone: Icons.table_rows_rounded,
          child: Column(
            children: [
              for (final MapEntry(key: k, value: v) in q.entries)
                Row(
                  children: [
                    Expanded(child: Text(k)),
                    Text(
                      '$v',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        CardGestao(
          titulo: 'Exportar rendimento final para o histórico',
          subtitulo: exportados == 0
              ? 'Ainda não exportado'
              : '$exportados aluno(s) já no histórico de $ano',
          icone: Icons.history_edu_rounded,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: () => _avisar(
                context,
                ref
                        .read(rendimentoProvider.notifier)
                        .exportarHistorico(t, ano) ??
                    'Rendimento final exportado para o histórico',
              ),
              child: const Text('Exportar'),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dependencias extends ConsumerWidget {
  const _Dependencias({required this.t, required this.ano});
  final TurmaEscolar t;
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alunos = ref.watch(listaDaTurmaProvider(t.id));
    final deps = [
      for (final x in ref.watch(rendimentoProvider).dependencias)
        if (alunos.any((a) => a.id == x.alunoId)) x,
    ];
    final nomes = {for (final a in alunos) a.id: a.nome};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: alunos.isEmpty
                ? null
                : () async {
                    var aluno = alunos.first.id;
                    final disc = TextEditingController(),
                        serie = TextEditingController(
                          text: t.nome.replaceAll(RegExp(r'\s+[A-Z]$'), ''),
                        );
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => StatefulBuilder(
                        builder: (ctx, set) => AlertDialog(
                          title: const Text('Dependência disciplinar'),
                          content: SizedBox(
                            width: 400,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: aluno,
                                  decoration: const InputDecoration(
                                    labelText: 'Aluno',
                                  ),
                                  items: [
                                    for (final a in alunos)
                                      DropdownMenuItem(
                                        value: a.id,
                                        child: Text(
                                          a.nome,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      set(() => aluno = v ?? aluno),
                                ),
                                TextField(
                                  controller: disc,
                                  decoration: const InputDecoration(
                                    labelText: 'Disciplina *',
                                  ),
                                ),
                                TextField(
                                  controller: serie,
                                  decoration: const InputDecoration(
                                    labelText: 'Série de origem',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Cadastrar'),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (ok == true && context.mounted) {
                      _avisar(
                        context,
                        ref
                                .read(rendimentoProvider.notifier)
                                .dependencia(
                                  DependenciaDisciplinar(
                                    alunoId: aluno,
                                    disciplina: disc.text.trim(),
                                    serieOrigem: serie.text.trim(),
                                    ano: ano,
                                  ),
                                ) ??
                            'Dependência cadastrada',
                      );
                    }
                  },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Cadastrar dependência'),
          ),
        ),
        if (deps.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma dependência na turma',
            icone: Icons.assignment_late_outlined,
          ),
        for (final x in deps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              x.cumprida ? Icons.check_circle_rounded : Icons.pending_outlined,
              color: x.cumprida ? CorGestao.success : CorGestao.warning,
            ),
            title: Text('${nomes[x.alunoId]} · ${x.disciplina}'),
            subtitle: Text('Série de origem ${x.serieOrigem} · ${x.ano}'),
            trailing: x.cumprida
                ? null
                : TextButton(
                    onPressed: () => ref
                        .read(rendimentoProvider.notifier)
                        .cumprir(x.alunoId, x.disciplina),
                    child: const Text('Cumprida'),
                  ),
          ),
      ],
    );
  }
}
