import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart';
import '../dados/diario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

CalendarioEscolar _calendarioDa(WidgetRef ref, TurmaEscolar t) =>
    ref
        .watch(calendariosRedeProvider)
        .where((c) => c.escolaId == t.escolaId && c.ano == t.anoLetivo)
        .firstOrNull ??
    calendarioModelo(id: 'modelo', escolaId: t.escolaId, ano: t.anoLetivo);

// ── lista de turmas (professor) / supervisão (gestão) ────────────────────

/// Itens 179, 188, 242 e 435 a 438.
class DiarioScreen extends ConsumerStatefulWidget {
  const DiarioScreen({super.key});

  @override
  ConsumerState<DiarioScreen> createState() => _DiarioState();
}

class _DiarioState extends ConsumerState<DiarioScreen> {
  late int _ano = ref.read(hojeGestaoProvider).year;
  String? _escola;
  String? _professor;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final todas = ref.watch(turmasDoDiarioProvider);
    final anos = {for (final t in todas) t.anoLetivo, _ano}.toList()..sort();
    final professores = {
      for (final t in todas)
        if (t.professorRegente.isNotEmpty) t.professorRegente,
    }.toList()..sort();
    final turmas = [
      for (final t in todas)
        if (t.anoLetivo == _ano &&
            (_escola == null || t.escolaId == _escola) &&
            (_professor == null || t.professorRegente == _professor))
          t,
    ];
    final diario = ref.watch(diarioProvider);
    return PaginaGestao(
      titulo: u.ehProfessor ? 'Meu diário de classe' : 'Diário de classe',
      subtitulo: u.ehProfessor
          ? 'Turmas em que você é regente'
          : 'Acompanhamento, comentários e validação dos diários (${u.daRede ? 'rede' : 'sua unidade'})',
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Ano letivo:',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            for (final a in anos)
              ChoiceChip(
                label: Text('$a'),
                selected: a == _ano,
                onSelected: (_) => setState(() => _ano = a),
              ),
            if (u.daRede)
              SizedBox(
                width: 320,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _escola,
                  decoration: const InputDecoration(labelText: 'Unidade'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todas')),
                    for (final e in escolas)
                      DropdownMenuItem(
                        value: e.id,
                        child: Text(e.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
            if (!u.ehProfessor)
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _professor,
                  decoration: const InputDecoration(labelText: 'Professor(a)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos')),
                    for (final p in professores)
                      DropdownMenuItem(
                        value: p,
                        child: Text(p, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _professor = v),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (turmas.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma turma',
            texto: 'Sem turma neste ano letivo.',
            icone: Icons.class_outlined,
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final t in turmas)
                SizedBox(
                  width: 300,
                  child: CardGestao(
                    onTap: () => context.push('/diario/${t.id}'),
                    icone: Icons.menu_book_rounded,
                    titulo: t.nome,
                    subtitulo:
                        '${escolaPorId(escolas, t.escolaId)?.nome ?? ''} · ${t.turno}',
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Text(
                          t.professorRegente.isEmpty
                              ? 'Sem regente'
                              : t.professorRegente,
                          style: const TextStyle(
                            color: CorGestao.textSecondary,
                          ),
                        ),
                        for (var b = 1; b <= 4; b++)
                          if (diario.situacoes['${t.id}|$b']?.validado ?? false)
                            EtiquetaGestao(
                              '$bº bim. validado',
                              cor: CorGestao.success,
                            )
                          else if (diario
                                  .situacoes['${t.id}|$b']
                                  ?.comentarios
                                  .isNotEmpty ??
                              false)
                            EtiquetaGestao(
                              '$bº bim. comentado',
                              cor: CorGestao.warning,
                            ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── diário de uma turma ──────────────────────────────────────────────────

class DiarioTurmaScreen extends ConsumerStatefulWidget {
  const DiarioTurmaScreen({super.key, required this.turmaId, this.aba});
  final String turmaId;
  final String? aba;

  static const abas = [
    ('frequencia', 'Frequência', Icons.fact_check_outlined),
    ('rendimento', 'Avaliações e rendimento', Icons.grading_rounded),
    ('final', 'Rendimento final', Icons.flag_outlined),
    ('atividades', 'Atividades', Icons.edit_note_rounded),
    ('ocorrencias', 'Ocorrências', Icons.report_outlined),
    ('reuniao', 'Reunião de pais', Icons.groups_rounded),
    ('antropometria', 'Antropometria', Icons.monitor_weight_outlined),
    ('escrita', 'Hipóteses de escrita', Icons.spellcheck_rounded),
  ];

  @override
  ConsumerState<DiarioTurmaScreen> createState() => _DiarioTurmaState();
}

class _DiarioTurmaState extends ConsumerState<DiarioTurmaScreen> {
  var _bim = 1;
  var _iniciou = false;

  @override
  Widget build(BuildContext context) {
    final t = turmaPorId(ref.watch(turmasDoDiarioProvider), widget.turmaId);
    if (t == null) {
      return const PaginaGestao(
        titulo: 'Turma não encontrada',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Você não tem acesso a esta turma',
            icone: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    final u = ref.watch(usuarioGestaoProvider);
    final cal = _calendarioDa(ref, t);
    final hoje = ref.watch(hojeGestaoProvider);
    if (!_iniciou) {
      _iniciou = true;
      _bim =
          bimestreDaData(cal, hoje) ??
          (hoje.isAfter(cal.bimestres.last.fim) ? 4 : 1);
    }
    final d = ref.watch(diarioProvider);
    final sit = d.situacoes['${t.id}|$_bim'] ?? const SituacaoDiario();
    final prazo = prazoDigitacao(cal, _bim);
    final bloqueado = u.ehProfessor && (sit.validado || hoje.isAfter(prazo));
    final escola = escolaPorId(ref.watch(escolasRedeProvider), t.escolaId);
    final sala = ref
        .watch(dependenciasProvider)
        .where((s) => s.id == t.dependenciaId)
        .firstOrNull;
    final alunos = ref.watch(listaDaTurmaProvider(t.id));
    final atual = DiarioTurmaScreen.abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, DiarioTurmaScreen.abas.length - 1);
    final aba = DiarioTurmaScreen.abas[atual].$1;
    final b = cal.bimestres[_bim - 1];

    return PaginaGestao(
      titulo: 'Diário — ${t.nome}',
      subtitulo: '${escola?.nome ?? ''} · ${t.professorRegente}',
      voltar: true,
      acoes: [
        OutlinedButton.icon(
          onPressed: () => _imprimir(t, escola?.nome ?? '', cal, alunos, d),
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Imprimir diário'),
        ),
        if (!u.ehProfessor) ...[
          OutlinedButton.icon(
            onPressed: () => _comentar(t),
            icon: const Icon(Icons.comment_outlined, size: 18),
            label: const Text('Comentar'),
          ),
          FilledButton.icon(
            onPressed: () {
              ref
                  .read(diarioProvider.notifier)
                  .validar(t.id, _bim, !sit.validado);
              _avisar(
                context,
                sit.validado
                    ? 'Validação retirada'
                    : 'Diário do $_bimº bimestre validado',
              );
            },
            icon: Icon(
              sit.validado ? Icons.lock_open_rounded : Icons.verified_rounded,
              size: 18,
            ),
            label: Text(
              sit.validado ? 'Retirar validação' : 'Validar bimestre',
            ),
          ),
        ],
      ],
      children: [
        CardGestao(
          child: Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              Text('Série: ${t.serie}'),
              Text('Período: ${t.turno} ${t.horaEntrada}–${t.horaSaida}'),
              Text(
                'Nº da turma: ${t.codigoCadastro.isEmpty ? '—' : t.codigoCadastro}',
              ),
              Text('Sala: ${sala?.nome ?? '—'}'),
              Text('Matriculados: ${alunos.length}'),
              Text('Ano letivo: ${t.anoLetivo}'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var x = 1; x <= 4; x++)
              ChoiceChip(
                label: Text('$xº bimestre'),
                selected: x == _bim,
                onSelected: (_) => setState(() => _bim = x),
              ),
            Text(
              '${fmtData(b.inicio)} a ${fmtData(b.fim)} · digitação até ${fmtData(prazo)}',
              style: const TextStyle(color: CorGestao.textSecondary),
            ),
          ],
        ),
        if (bloqueado) ...[
          const SizedBox(height: 10),
          EtiquetaGestao(
            sit.validado
                ? 'Bimestre validado pela gestão: somente leitura'
                : 'Prazo de digitação encerrado: somente leitura',
            cor: CorGestao.danger,
            icone: Icons.lock_rounded,
          ),
        ],
        if (sit.comentarios.isNotEmpty) ...[
          const SizedBox(height: 10),
          CardGestao(
            titulo: 'Comentários da gestão',
            icone: Icons.forum_outlined,
            corIcone: CorGestao.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in sit.comentarios)
                  Text('${c.autor} (${fmtData(c.em)}): ${c.texto}'),
                if (sit.validado)
                  Text(
                    'Validado por ${sit.validadoPor} em ${fmtData(sit.validadoEm!)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, x) in DiarioTurmaScreen.abas.indexed)
                if (x.$1 != 'escrita' ||
                    t.etapa == Etapa.anosIniciais ||
                    t.etapa.infantil)
                  if (x.$1 != 'rendimento' && x.$1 != 'final' ||
                      !t.etapa.infantil)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(x.$3, size: 18),
                        label: Text(x.$2),
                        selected: i == atual,
                        onSelected: (_) =>
                            context.replace('/diario/${t.id}?aba=${x.$1}'),
                      ),
                    ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (aba) {
          'rendimento' => _Rendimento(
            t: t,
            bim: _bim,
            alunos: alunos,
            bloqueado: bloqueado,
            cal: cal,
          ),
          'final' => _Final(
            t: t,
            alunos: alunos,
            bloqueado: bloqueado,
            cal: cal,
          ),
          'atividades' => _Atividades(
            t: t,
            bloqueado: bloqueado,
            escola: escola?.nome ?? '',
          ),
          'ocorrencias' => _Ocorrencias(
            t: t,
            alunos: alunos,
            bloqueado: bloqueado,
          ),
          'reuniao' => _Reuniao(t: t, alunos: alunos, bloqueado: bloqueado),
          'antropometria' => _Antropometria(
            t: t,
            alunos: alunos,
            bloqueado: bloqueado,
          ),
          'escrita' => _Escrita(
            t: t,
            alunos: alunos,
            bim: _bim,
            bloqueado: bloqueado,
          ),
          _ => _Frequencia(
            t: t,
            alunos: alunos,
            bloqueado: bloqueado,
            cal: cal,
            bim: _bim,
          ),
        },
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _comentar(TurmaEscolar t) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comentário — $_bimº bimestre'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: c,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Visível pro professor e pra equipe gestora',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Comentar'),
          ),
        ],
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty) {
      ref.read(diarioProvider.notifier).comentar(t.id, _bim, c.text.trim());
    }
  }

  Future<void> _imprimir(
    TurmaEscolar t,
    String escola,
    CalendarioEscolar cal,
    List<AlunoEscolar> alunos,
    DiarioDados d,
  ) async {
    final b = cal.bimestres[_bim - 1];
    final campos = <(String, String)>[
      for (final (i, a) in alunos.indexed)
        (
          '${i + 1}. ${a.nome}',
          'faltas no bimestre: ${faltasNoPeriodo(d, t.id, a.id, b.inicio, b.fim)} · '
              '${[for (final disc in componentesPolivalente)
                if (mediaBimestre(d, t.id, disc, _bim, a.id) case final m?) '${disc.split(' ').first}: ${fmtDec(m)}'].join(' · ')}',
        ),
    ];
    final pdf = await gerarPdfDocumento(
      orgao: orgaoEducacao,
      unidade: escola,
      titulo: 'Diário de classe — ${t.nome} — $_bimº bimestre ${t.anoLetivo}',
      texto:
          'Professor(a): ${t.professorRegente} · Período: ${t.turno} · ${fmtData(b.inicio)} a ${fmtData(b.fim)}',
      campos: campos,
      assinaturas: const ['Professor(a)', 'Coordenação pedagógica'],
      emitidoEm: DateTime.now(),
    );
    baixarArquivo(pdf, 'diario-${t.id}-bim$_bim.pdf', 'application/pdf');
  }
}

// ── frequência (216, 217, 227) ───────────────────────────────────────────

class _Frequencia extends ConsumerStatefulWidget {
  const _Frequencia({
    required this.t,
    required this.alunos,
    required this.bloqueado,
    required this.cal,
    required this.bim,
  });
  final TurmaEscolar t;
  final List<AlunoEscolar> alunos;
  final bool bloqueado;
  final CalendarioEscolar cal;
  final int bim;

  @override
  ConsumerState<_Frequencia> createState() => _FrequenciaState();
}

class _FrequenciaState extends ConsumerState<_Frequencia> {
  DateTime? _dia;
  Set<String>? _ausentes;

  @override
  Widget build(BuildContext context) {
    final legendas = ref.watch(legendasPorIdProvider);
    final hoje = ref.watch(hojeGestaoProvider);
    final dias = diasLetivosDaTurma(
      widget.t,
      ref.watch(calendariosRedeProvider),
      legendas,
      hoje,
    );
    final d = ref.watch(diarioProvider);
    final dia = _dia ?? (dias.isEmpty ? soDia(hoje) : dias.last);
    final k = diaIso(dia);
    final ausentes = _ausentes ?? {...?d.faltas[widget.t.id]?[k]};
    final lancada = d.chamadas[widget.t.id]?.contains(k) ?? false;
    final b = widget.cal.bimestres[widget.bim - 1];
    final mesIni = DateTime(dia.year, dia.month),
        mesFim = DateTime(dia.year, dia.month + 1, 0);
    final pode = !widget.bloqueado && dias.contains(dia);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final x = await showDatePicker(
                  context: context,
                  initialDate: dia,
                  firstDate: DateTime(widget.t.anoLetivo),
                  lastDate: hoje,
                  selectableDayPredicate: (x) => dias.contains(soDia(x)),
                );
                if (x != null) {
                  setState(() {
                    _dia = soDia(x);
                    _ausentes = null;
                  });
                }
              },
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text('Dia ${fmtData(dia)}'),
            ),
            EtiquetaGestao(
              lancada ? 'Chamada lançada' : 'Sem chamada',
              cor: lancada ? CorGestao.success : CorGestao.warning,
            ),
            TextButton(
              onPressed: pode ? () => setState(() => _ausentes = {}) : null,
              child: const Text('Todos presentes'),
            ),
            TextButton(
              onPressed: pode
                  ? () => setState(
                      () => _ausentes = {for (final a in widget.alunos) a.id},
                    )
                  : null,
              child: const Text('Todos ausentes'),
            ),
            FilledButton.icon(
              onPressed: pode
                  ? () {
                      ref
                          .read(diarioProvider.notifier)
                          .chamada(widget.t.id, dia, ausentes);
                      setState(() => _ausentes = null);
                      _avisar(
                        context,
                        'Chamada de ${fmtData(dia)} salva · ${ausentes.length} falta(s)',
                      );
                    }
                  : null,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: const Text('Salvar chamada'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Só dias letivos do calendário da escola. Faltas no mês de ${dia.month.toString().padLeft(2, '0')}/${dia.year} e no ${widget.bim}º bimestre.',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 8),
        CardGestao(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (i, a) in widget.alunos.indexed)
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 14,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  title: InkWell(
                    onTap: () => context.push('/alunos/${a.id}/prontuario'),
                    child: Text(a.nome),
                  ),
                  subtitle: Text(
                    'mês: ${faltasNoPeriodo(d, widget.t.id, a.id, mesIni, mesFim)} falta(s) · '
                    'bimestre: ${faltasNoPeriodo(d, widget.t.id, a.id, b.inicio, b.fim)}',
                  ),
                  trailing: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: true, label: Text('P')),
                      ButtonSegment(value: false, label: Text('F')),
                    ],
                    selected: {!ausentes.contains(a.id)},
                    onSelectionChanged: pode
                        ? (s) => setState(() {
                            final n = {...ausentes};
                            s.first ? n.remove(a.id) : n.add(a.id);
                            _ausentes = n;
                          })
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── avaliações e rendimento (218 a 224, 226) ─────────────────────────────

class _Rendimento extends ConsumerStatefulWidget {
  const _Rendimento({
    required this.t,
    required this.bim,
    required this.alunos,
    required this.bloqueado,
    required this.cal,
  });
  final TurmaEscolar t;
  final int bim;
  final List<AlunoEscolar> alunos;
  final bool bloqueado;
  final CalendarioEscolar cal;

  @override
  ConsumerState<_Rendimento> createState() => _RendimentoState();
}

class _RendimentoState extends ConsumerState<_Rendimento> {
  var _disc = componentesPolivalente.first;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(diarioProvider);
    final n = ref.read(diarioProvider.notifier);
    final t = widget.t;
    final avs = [
      for (final a in d.avaliacoes)
        if (a.turmaId == t.id &&
            a.disciplina == _disc &&
            a.bimestre == widget.bim)
          a,
    ];
    final b = widget.cal.bimestres[widget.bim - 1];
    final chave = '${t.id}|$_disc|${widget.bim}';
    final f = d.fechamentos[chave] ?? const FechamentoBimestre();
    final pode = !widget.bloqueado;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in componentesPolivalente)
              ChoiceChip(
                label: Text(c),
                selected: c == _disc,
                onSelected: (_) => setState(() => _disc = c),
              ),
          ],
        ),
        TituloSecao(
          'Avaliações do $_disc — ${widget.bim}º bimestre',
          acao: pode
              ? TextButton.icon(
                  onPressed: () => _nova(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nova avaliação'),
                )
              : null,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in avs)
              InputChip(
                label: Text(
                  '${a.sigla} · ${a.nome} · ${a.tipo == TipoAvaliacao.calculada ? 'peso ${fmtDec(a.peso)}' : 'somada'}',
                ),
                onDeleted: pode ? () => n.removerAvaliacao(a.id) : null,
              ),
            if (avs.isEmpty)
              const Text(
                'Nenhuma avaliação configurada.',
                style: TextStyle(color: CorGestao.textSecondary),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (avs.isNotEmpty)
          CardGestao(
            padding: EdgeInsets.zero,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                columns: [
                  const DataColumn(label: Text('Nº')),
                  const DataColumn(label: Text('Aluno')),
                  for (final a in avs)
                    DataColumn(label: Text(a.sigla), numeric: true),
                  const DataColumn(label: Text('Média'), numeric: true),
                  const DataColumn(label: Text('Faltas'), numeric: true),
                  const DataColumn(label: Text('Compens.'), numeric: true),
                ],
                rows: [
                  for (final (i, al) in widget.alunos.indexed)
                    DataRow(
                      cells: [
                        DataCell(Text('${i + 1}')),
                        DataCell(Text(al.nome)),
                        for (final a in avs)
                          DataCell(
                            SizedBox(
                              width: 52,
                              child: TextFormField(
                                key: ValueKey('nota-${a.id}-${al.id}'),
                                initialValue: d.notas[a.id]?[al.id] == null
                                    ? ''
                                    : fmtDec(d.notas[a.id]![al.id]!),
                                enabled: pode,
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                ),
                                onChanged: (v) => n.nota(
                                  a.id,
                                  al.id,
                                  double.tryParse(v.replaceAll(',', '.')),
                                ),
                              ),
                            ),
                          ),
                        DataCell(
                          Text(() {
                            final m = mediaBimestre(
                              d,
                              t.id,
                              _disc,
                              widget.bim,
                              al.id,
                            );
                            return m == null ? '—' : fmtDec(m);
                          }()),
                        ),
                        DataCell(
                          Text(
                            '${faltasNoPeriodo(d, t.id, al.id, b.inicio, b.fim)}',
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 44,
                            child: TextFormField(
                              initialValue:
                                  '${d.compensacoes['$chave|${al.id}'] ?? ''}',
                              enabled: pode,
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                              ),
                              onChanged: (v) => n.compensar(
                                '$chave|${al.id}',
                                int.tryParse(v) ?? 0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        const TituloSecao('Aulas e ata do conselho de classe'),
        CardGestao(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _CampoNum(
                'Aulas dadas',
                f.aulasDadas,
                pode,
                (v) => n.fechamento(chave, _f(f, dadas: v)),
              ),
              _CampoNum(
                'Aulas previstas',
                f.aulasPrevistas,
                pode,
                (v) => n.fechamento(chave, _f(f, previstas: v)),
              ),
              _CampoTexto(
                'Desempenho da classe',
                f.desempenho,
                pode,
                (v) => n.fechamento(chave, _f(f, desempenho: v)),
              ),
              _CampoTexto(
                'Causas do aproveitamento insuficiente',
                f.causas,
                pode,
                (v) => n.fechamento(chave, _f(f, causas: v)),
              ),
              _CampoTexto(
                'Proposta de solução',
                f.proposta,
                pode,
                (v) => n.fechamento(chave, _f(f, proposta: v)),
              ),
              _CampoTexto(
                'Observação',
                f.observacao,
                pode,
                (v) => n.fechamento(chave, _f(f, observacao: v)),
              ),
              Text(
                f.digitadoEm == null
                    ? 'Ainda não digitada'
                    : 'Digitada em ${fmtData(f.digitadoEm!)}',
                style: const TextStyle(color: CorGestao.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  FechamentoBimestre _f(
    FechamentoBimestre f, {
    int? dadas,
    int? previstas,
    String? desempenho,
    String? causas,
    String? proposta,
    String? observacao,
  }) => FechamentoBimestre(
    aulasDadas: dadas ?? f.aulasDadas,
    aulasPrevistas: previstas ?? f.aulasPrevistas,
    desempenho: desempenho ?? f.desempenho,
    causas: causas ?? f.causas,
    proposta: proposta ?? f.proposta,
    observacao: observacao ?? f.observacao,
    digitadoEm: DateTime.now(),
  );

  Future<void> _nova() async {
    final sigla = TextEditingController();
    final nome = TextEditingController();
    var tipo = TipoAvaliacao.calculada;
    var peso = 1.0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Nova avaliação — $_disc'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 100,
                      child: TextField(
                        controller: sigla,
                        maxLength: 4,
                        decoration: const InputDecoration(
                          labelText: 'Sigla *',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: nome,
                        decoration: const InputDecoration(labelText: 'Nome *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<TipoAvaliacao>(
                  isExpanded: true,
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final x in TipoAvaliacao.values)
                      DropdownMenuItem(value: x, child: Text(x.rotulo)),
                  ],
                  onChanged: (v) => set(() => tipo = v ?? tipo),
                ),
                if (tipo == TipoAvaliacao.calculada)
                  Row(
                    children: [
                      const Expanded(child: Text('Peso')),
                      IconButton(
                        onPressed: peso > 1 ? () => set(() => peso--) : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text(
                        fmtDec(peso),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      IconButton(
                        onPressed: () => set(() => peso++),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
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
              onPressed: () {
                if (sigla.text.trim().isNotEmpty &&
                    nome.text.trim().isNotEmpty) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    ref
        .read(diarioProvider.notifier)
        .novaAvaliacao(
          AvaliacaoDiario(
            id: 'av-${DateTime.now().microsecondsSinceEpoch}',
            turmaId: widget.t.id,
            disciplina: _disc,
            bimestre: widget.bim,
            sigla: sigla.text.trim().toUpperCase(),
            nome: nome.text.trim(),
            tipo: tipo,
            peso: tipo == TipoAvaliacao.calculada ? peso : 0,
          ),
        );
  }
}

class _CampoNum extends StatelessWidget {
  const _CampoNum(this.rotulo, this.valor, this.pode, this.salvar);
  final String rotulo;
  final int valor;
  final bool pode;
  final ValueChanged<int> salvar;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 160,
    child: TextFormField(
      initialValue: valor == 0 ? '' : '$valor',
      enabled: pode,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: rotulo),
      onChanged: (v) => salvar(int.tryParse(v) ?? 0),
    ),
  );
}

class _CampoTexto extends StatelessWidget {
  const _CampoTexto(this.rotulo, this.valor, this.pode, this.salvar);
  final String rotulo;
  final String valor;
  final bool pode;
  final ValueChanged<String> salvar;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 460,
    child: TextFormField(
      initialValue: valor,
      enabled: pode,
      minLines: 2,
      maxLines: 4,
      decoration: InputDecoration(labelText: rotulo),
      onChanged: salvar,
    ),
  );
}

// ── rendimento final (223) ───────────────────────────────────────────────

class _Final extends ConsumerWidget {
  const _Final({
    required this.t,
    required this.alunos,
    required this.bloqueado,
    required this.cal,
  });
  final TurmaEscolar t;
  final List<AlunoEscolar> alunos;
  final bool bloqueado;
  final CalendarioEscolar cal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diarioProvider);
    final hoje = ref.watch(hojeGestaoProvider);
    final dias = d.chamadas[t.id]?.length ?? 0;
    final minimoMedia = ref.watch(mediaMinimaProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Frequência mínima: ${fmtDec(frequenciaMinima(t), 0)}% (LDB). Média mínima: ${fmtDec(minimoMedia)} (regimento da rede — exemplo). '
          'O sistema sugere; a decisão final é registrada pelo professor/conselho.',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 8),
        CardGestao(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (i, a) in alunos.indexed)
                () {
                  final faltas = faltasNoPeriodo(
                    d,
                    t.id,
                    a.id,
                    DateTime(t.anoLetivo),
                    hoje,
                  );
                  final freq = dias == 0 ? 100.0 : (dias - faltas) / dias * 100;
                  final medias = [
                    for (final disc in componentesPolivalente)
                      for (var b = 1; b <= 4; b++)
                        ?mediaBimestre(d, t.id, disc, b, a.id),
                  ];
                  final anual = medias.isEmpty
                      ? null
                      : medias.reduce((x, y) => x + y) / medias.length;
                  final sug = sugestaoFinal(
                    frequencia: freq,
                    minimoFrequencia: frequenciaMinima(t),
                    mediaAnual: anual,
                    mediaMinima: minimoMedia,
                  );
                  final atual = d.finais['${t.id}|${a.id}'];
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 14,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    title: Text(a.nome),
                    subtitle: Text(
                      'Frequência ${fmtPct(freq)} · média ${anual == null ? '—' : fmtDec(anual)} · sugestão: ${sug.rotulo}',
                    ),
                    trailing: SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<RendimentoFinal?>(
                        isExpanded: true,
                        initialValue: atual,
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Rendimento final',
                        ),
                        items: [
                          for (final r in RendimentoFinal.values)
                            DropdownMenuItem(
                              value: r,
                              child: Text(
                                r.rotulo,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: bloqueado
                            ? null
                            : (v) => v == null
                                  ? null
                                  : ref
                                        .read(diarioProvider.notifier)
                                        .rendimentoFinal(t.id, a.id, v),
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ),
      ],
    );
  }
}

// ── atividades (225, 230, 235, 236) ──────────────────────────────────────

class _Atividades extends ConsumerWidget {
  const _Atividades({
    required this.t,
    required this.bloqueado,
    required this.escola,
  });
  final TurmaEscolar t;
  final bool bloqueado;
  final String escola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = [
      for (final a in ref.watch(diarioProvider).atividades)
        if (a.turmaId == t.id) a,
    ]..sort((a, b) => b.data.compareTo(a.data));
    return CardGestao(
      titulo: t.etapa.infantil
          ? 'Atividades do dia (educação infantil)'
          : 'Atividades desenvolvidas',
      acao: Wrap(
        children: [
          IconButton(
            tooltip: 'Imprimir atividades',
            onPressed: () async {
              final b = await gerarPdfDocumento(
                orgao: orgaoEducacao,
                unidade: escola,
                titulo: 'Atividades desenvolvidas — ${t.nome}',
                campos: [
                  for (final a in lista)
                    (
                      '${fmtData(a.data)} · ${a.disciplina}',
                      '${a.descricao}${a.habilidades.isEmpty ? '' : ' (${a.habilidades})'}',
                    ),
                ],
                emitidoEm: DateTime.now(),
              );
              baixarArquivo(b, 'atividades-${t.id}.pdf', 'application/pdf');
            },
            icon: const Icon(Icons.print_outlined),
          ),
          if (!bloqueado)
            IconButton(
              tooltip: 'Registrar atividade',
              onPressed: () => _nova(context, ref),
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
      child: lista.isEmpty
          ? const Text('Nenhuma atividade registrada.')
          : Column(
              children: [
                for (final a in lista)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(a.descricao),
                    subtitle: Text(
                      '${fmtData(a.data)} · ${a.disciplina}${a.habilidades.isEmpty ? '' : ' · BNCC ${a.habilidades}'}',
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    final desc = TextEditingController();
    final bncc = TextEditingController();
    var disc = t.etapa.infantil
        ? 'Campos de experiência'
        : componentesPolivalente.first;
    var data = soDia(ref.read(hojeGestaoProvider));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Registrar atividade'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final x = await showDatePicker(
                      context: ctx,
                      initialDate: data,
                      firstDate: DateTime(t.anoLetivo),
                      lastDate: DateTime(t.anoLetivo, 12, 31),
                    );
                    if (x != null) set(() => data = x);
                  },
                  icon: const Icon(Icons.event_rounded),
                  label: Text(fmtData(data)),
                ),
                if (!t.etapa.infantil) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: disc,
                    decoration: const InputDecoration(labelText: 'Componente'),
                    items: [
                      for (final c in componentesPolivalente)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) => set(() => disc = v ?? disc),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: desc,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'O que foi trabalhado *',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bncc,
                  decoration: const InputDecoration(
                    labelText: 'Habilidades da BNCC',
                    hintText: 'EF05LP01, EF05MA03',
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
              onPressed: () {
                if (desc.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    ref
        .read(diarioProvider.notifier)
        .atividade(
          AtividadeDiario(
            id: 'at-${DateTime.now().microsecondsSinceEpoch}',
            turmaId: t.id,
            data: data,
            disciplina: disc,
            descricao: desc.text.trim(),
            habilidades: bncc.text.trim().toUpperCase(),
          ),
        );
  }
}

// ── ocorrências (229) ────────────────────────────────────────────────────

class _Ocorrencias extends ConsumerWidget {
  const _Ocorrencias({
    required this.t,
    required this.alunos,
    required this.bloqueado,
  });
  final TurmaEscolar t;
  final List<AlunoEscolar> alunos;
  final bool bloqueado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = [
      for (final o in ref.watch(diarioProvider).ocorrencias)
        if (o.turmaId == t.id) o,
    ];
    return CardGestao(
      titulo: 'Ocorrências individuais',
      acao: bloqueado
          ? null
          : IconButton(
              tooltip: 'Nova ocorrência',
              onPressed: () => _nova(context, ref),
              icon: const Icon(Icons.add_rounded),
            ),
      child: lista.isEmpty
          ? const Text('Nenhuma ocorrência.')
          : Column(
              children: [
                for (final o in lista)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.report_outlined,
                      color: CorGestao.warning,
                    ),
                    title: Text(
                      alunoPorId(alunos, o.alunoId)?.nome ?? o.alunoId,
                    ),
                    subtitle: Text(
                      '${fmtData(o.data)} · ${o.tipo.rotulo} · ${o.descricao}',
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    var aluno = alunos.first.id;
    var tipo = TipoOcorrencia.pedagogica;
    final desc = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nova ocorrência'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: aluno,
                  decoration: const InputDecoration(labelText: 'Aluno'),
                  items: [
                    for (final a in alunos)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(a.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => aluno = v ?? aluno),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<TipoOcorrencia>(
                  isExpanded: true,
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final x in TipoOcorrencia.values)
                      DropdownMenuItem(value: x, child: Text(x.rotulo)),
                  ],
                  onChanged: (v) => set(() => tipo = v ?? tipo),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: desc,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Descrição *'),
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
              onPressed: () {
                if (desc.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    ref
        .read(diarioProvider.notifier)
        .ocorrencia(
          Ocorrencia(
            id: 'oc-${DateTime.now().microsecondsSinceEpoch}',
            alunoId: aluno,
            turmaId: t.id,
            data: ref.read(hojeGestaoProvider),
            tipo: tipo,
            descricao: desc.text.trim(),
          ),
        );
  }
}

// ── reunião de pais (237) ────────────────────────────────────────────────

class _Reuniao extends ConsumerWidget {
  const _Reuniao({
    required this.t,
    required this.alunos,
    required this.bloqueado,
  });
  final TurmaEscolar t;
  final List<AlunoEscolar> alunos;
  final bool bloqueado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reunioes = [
      for (final r in ref.watch(diarioProvider).reunioes)
        if (r.turmaId == t.id) r,
    ];
    final n = ref.read(diarioProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!bloqueado)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => n.reuniao(
                ReuniaoPais(
                  id: 'rp-${DateTime.now().microsecondsSinceEpoch}',
                  turmaId: t.id,
                  data: ref.read(hojeGestaoProvider),
                  pauta: 'Reunião de pais',
                  presentes: const {},
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova reunião (hoje)'),
            ),
          ),
        for (final r in reunioes)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CardGestao(
              titulo: '${r.pauta} · ${fmtData(r.data)}',
              subtitulo:
                  'Responsáveis presentes: ${r.presentes.length} de ${alunos.length}',
              child: Column(
                children: [
                  for (final a in alunos)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('Responsável de ${a.nome}'),
                      subtitle: Text(a.responsavelNome),
                      value: r.presentes.contains(a.id),
                      onChanged: bloqueado
                          ? null
                          : (v) => n.reuniao(
                              ReuniaoPais(
                                id: r.id,
                                turmaId: r.turmaId,
                                data: r.data,
                                pauta: r.pauta,
                                presentes: v == true
                                    ? {...r.presentes, a.id}
                                    : {
                                        for (final x in r.presentes)
                                          if (x != a.id) x,
                                      },
                              ),
                            ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── antropometria (238) ──────────────────────────────────────────────────

class _Antropometria extends ConsumerWidget {
  const _Antropometria({
    required this.t,
    required this.alunos,
    required this.bloqueado,
  });
  final TurmaEscolar t;
  final List<AlunoEscolar> alunos;
  final bool bloqueado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medidas = ref.watch(diarioProvider).medidas;
    final hoje = ref.watch(hojeGestaoProvider);
    int idade(AlunoEscolar a) {
      final p = a.dataNascimento.split('/');
      if (p.length != 3) return 0;
      final n = DateTime(int.parse(p[2]), int.parse(p[1]), int.parse(p[0]));
      return hoje.year -
          n.year -
          (hoje.month < n.month || (hoje.month == n.month && hoje.day < n.day)
              ? 1
              : 0);
    }

    return CardGestao(
      titulo: 'Dados antropométricos',
      subtitulo: 'IMC calculado automaticamente (peso ÷ altura²)',
      child: Column(
        children: [
          for (final a in alunos)
            () {
              final ms = [
                for (final m in medidas)
                  if (m.alunoId == a.id) m,
              ]..sort((x, y) => x.data.compareTo(y.data));
              final u = ms.lastOrNull;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(a.nome),
                subtitle: Text(
                  '${a.sexo.isEmpty ? '' : '${a.sexo} · '}${idade(a)} anos'
                  '${u == null ? ' · sem medida' : ' · ${fmtDec(u.pesoKg)} kg · ${fmtDec(u.alturaM, 2)} m · IMC ${fmtDec(u.imc)} · ${fmtData(u.data)}'}',
                ),
                trailing: bloqueado
                    ? null
                    : IconButton(
                        tooltip: 'Nova medida',
                        onPressed: () => _medir(context, ref, a),
                        icon: const Icon(Icons.add_rounded),
                      ),
              );
            }(),
        ],
      ),
    );
  }

  Future<void> _medir(
    BuildContext context,
    WidgetRef ref,
    AlunoEscolar a,
  ) async {
    final peso = TextEditingController();
    final altura = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Medida — ${a.nome}'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: peso,
                decoration: const InputDecoration(labelText: 'Peso (kg)'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: altura,
                decoration: const InputDecoration(labelText: 'Altura (m)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    final p = double.tryParse(peso.text.replaceAll(',', '.'));
    final h = double.tryParse(altura.text.replaceAll(',', '.'));
    if (ok != true || p == null || h == null || h <= 0) return;
    ref
        .read(diarioProvider.notifier)
        .medida(
          Medida(
            alunoId: a.id,
            data: ref.read(hojeGestaoProvider),
            pesoKg: p,
            alturaM: h,
          ),
        );
  }
}

// ── hipóteses de escrita (239) ───────────────────────────────────────────

class _Escrita extends ConsumerWidget {
  const _Escrita({
    required this.t,
    required this.alunos,
    required this.bim,
    required this.bloqueado,
  });
  final TurmaEscolar t;
  final List<AlunoEscolar> alunos;
  final int bim;
  final bool bloqueado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(diarioProvider).hipoteses;
    final cont = <HipoteseEscrita, int>{};
    for (final a in alunos) {
      final x = h[a.id]?[bim];
      if (x != null) cont.update(x, (n) => n + 1, ifAbsent: () => 1);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final x in HipoteseEscrita.values)
              EtiquetaGestao(
                '${x.rotulo}: ${cont[x] ?? 0}',
                cor: CorGestao.primary,
              ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Níveis da psicogênese da língua escrita (Ferreiro e Teberosky). Registro da sondagem do bimestre.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 8),
        CardGestao(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final a in alunos)
                ListTile(
                  dense: true,
                  title: Text(a.nome),
                  trailing: SizedBox(
                    width: 240,
                    child: DropdownButtonFormField<HipoteseEscrita?>(
                      isExpanded: true,
                      initialValue: h[a.id]?[bim],
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Hipótese',
                      ),
                      items: [
                        for (final x in HipoteseEscrita.values)
                          DropdownMenuItem(
                            value: x,
                            child: Text(
                              x.rotulo,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: bloqueado
                          ? null
                          : (v) => v == null
                                ? null
                                : ref
                                      .read(diarioProvider.notifier)
                                      .hipotese(a.id, bim, v),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
