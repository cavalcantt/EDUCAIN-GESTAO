import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

int _ativosNa(WidgetRef ref, String turmaId) => ref
    .watch(matriculasRedeProvider)
    .where((m) => m.turmaId == turmaId && m.ativa)
    .length;

Future<DateTime?> _escolherData(BuildContext context, String ajuda) =>
    showDatePicker(
      context: context,
      helpText: ajuda,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );

// ── turmas da unidade ────────────────────────────────────────────────────

/// Coleta de turmas, salas e autorização (itens 455 a 459, 473, 495 a 501
/// e 513).
class TurmasEscolaScreen extends ConsumerStatefulWidget {
  const TurmasEscolaScreen({super.key, required this.escolaId});
  final String escolaId;

  @override
  ConsumerState<TurmasEscolaScreen> createState() => _TurmasEscolaState();
}

class _TurmasEscolaState extends ConsumerState<TurmasEscolaScreen> {
  late int _ano = ref.read(hojeGestaoProvider).year;

  @override
  Widget build(BuildContext context) {
    final escola = escolaPorId(ref.watch(escolasProvider), widget.escolaId);
    if (escola == null) {
      return const PaginaGestao(
        titulo: 'Unidade não encontrada',
        voltar: true,
        children: [VazioGestao(titulo: 'Unidade não encontrada')],
      );
    }
    final todas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == escola.id) t,
    ];
    final anos = {for (final t in todas) t.anoLetivo, _ano}.toList()..sort();
    final doAno = todas.where((t) => t.anoLetivo == _ano).toList();
    final salas = [
      for (final d in ref.watch(dependenciasProvider))
        if (d.escolaId == escola.id) d,
    ];
    final turnosUsados = {for (final t in doAno) t.turno};
    final porSerie = <String, List<TurmaEscolar>>{};
    for (final t in doAno..sort((a, b) => a.nome.compareTo(b.nome))) {
      porSerie.putIfAbsent(t.serie, () => []).add(t);
    }

    return PaginaGestao(
      titulo: 'Turmas',
      subtitulo: escola.nome,
      voltar: true,
      acoes: [
        FilledButton.icon(
          onPressed: () => _coletar(context, escola.id, salas),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Coletar turma'),
        ),
      ],
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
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
          ],
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Horário de atendimento',
          icone: Icons.schedule_rounded,
          child: Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              if (turnosUsados.isEmpty)
                const Text('Nenhuma turma coletada neste ano.')
              else
                for (final t in turnos)
                  if (turnosUsados.contains(t))
                    Text(
                      '$t: ${horarioDoTurno(t).$1} às ${horarioDoTurno(t).$2}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
            ],
          ),
        ),
        TituloSecao(
          'Turmas por série',
          subtitulo: '${doAno.length} turmas · toque pra abrir a lista',
        ),
        if (doAno.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma turma neste ano',
            texto: 'Use "Coletar turma" pra montar o quadro do ano letivo.',
            icone: Icons.class_outlined,
          )
        else
          for (final MapEntry(key: serie, value: ts) in porSerie.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Text(
                '$serie · ${ts.fold(0, (s, t) => s + _ativosNa(ref, t.id))} alunos ativos',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            for (final t in ts) _LinhaTurma(t: t, salas: salas),
          ],
        TituloSecao(
          'Salas',
          subtitulo: 'Espaços habilitados pra aula e quem usa cada turno',
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final s in salas)
              SizedBox(
                width: 260,
                child: CardGestao(
                  titulo: s.nome,
                  subtitulo: s.habilitadaAula
                      ? 'Até ${s.capacidade} alunos'
                      : 'Não habilitada pra aula',
                  icone: Icons.meeting_room_rounded,
                  corIcone: s.habilitadaAula
                      ? CorGestao.primary
                      : CorGestao.textSecondary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final turno in turnos)
                        if (doAno.where(
                              (t) =>
                                  t.dependenciaId == s.id && t.turno == turno,
                            )
                            case final ts when ts.isNotEmpty)
                          Text('$turno: ${ts.map((t) => t.nome).join(', ')}'),
                      if (!doAno.any((t) => t.dependenciaId == s.id))
                        const Text(
                          'Livre',
                          style: TextStyle(color: CorGestao.textSecondary),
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

  Future<void> _coletar(
    BuildContext context,
    String escolaId,
    List<Dependencia> salas,
  ) async {
    final habilitadas = salas.where((s) => s.habilitadaAula).toList();
    var etapa = Etapa.anosIniciais;
    var serie = seriesPorEtapa[etapa]!.first;
    final letra = TextEditingController(text: 'A');
    var turno = turnos.first;
    var sala = habilitadas.isEmpty ? '' : habilitadas.first.id;
    var multi = false;
    final multiSeries = <String>{};
    var semestral = false;
    var capacidade = 25;
    String? erro;
    final n = ref.read(turmasRedeProvider.notifier);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Coletar turma — $_ano'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Etapa>(
                    initialValue: etapa,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Nível'),
                    items: [
                      for (final e in Etapa.values)
                        DropdownMenuItem(value: e, child: Text(e.nome)),
                    ],
                    onChanged: (v) => set(() {
                      etapa = v ?? etapa;
                      serie = seriesPorEtapa[etapa]!.first;
                    }),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: serie,
                          decoration: const InputDecoration(
                            labelText: 'Série/ano',
                          ),
                          items: [
                            for (final s in seriesPorEtapa[etapa]!)
                              DropdownMenuItem(value: s, child: Text(s)),
                          ],
                          onChanged: (v) => set(() => serie = v ?? serie),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: letra,
                          maxLength: 2,
                          decoration: const InputDecoration(
                            labelText: 'Turma',
                            counterText: '',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: turno,
                          decoration: const InputDecoration(labelText: 'Turno'),
                          items: [
                            for (final t in turnos)
                              DropdownMenuItem(
                                value: t,
                                child: Text(
                                  '$t (${horarioDoTurno(t).$1}–${horarioDoTurno(t).$2})',
                                ),
                              ),
                          ],
                          onChanged: (v) => set(() => turno = v ?? turno),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: sala.isEmpty ? null : sala,
                          decoration: const InputDecoration(labelText: 'Sala'),
                          items: [
                            for (final s in habilitadas)
                              DropdownMenuItem(
                                value: s.id,
                                child: Text(s.nome),
                              ),
                          ],
                          onChanged: (v) => set(() => sala = v ?? sala),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(child: Text('Vagas')),
                      IconButton(
                        onPressed: capacidade > 5
                            ? () => set(() => capacidade--)
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text(
                        '$capacidade',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      IconButton(
                        onPressed: () => set(() => capacidade++),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Curso semestral'),
                    value: semestral,
                    onChanged: (v) => set(() => semestral = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Turma multisseriada'),
                    subtitle: const Text(
                      'Pode dividir a sala com outra multisseriada',
                    ),
                    value: multi,
                    onChanged: (v) => set(() => multi = v),
                  ),
                  if (multi)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in seriesPorEtapa[etapa]!)
                          FilterChip(
                            label: Text(s),
                            selected: multiSeries.contains(s),
                            onSelected: (v) => set(
                              () => v
                                  ? multiSeries.add(s)
                                  : multiSeries.remove(s),
                            ),
                          ),
                      ],
                    ),
                  if (erro != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      erro!,
                      style: const TextStyle(
                        color: CorGestao.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final (e, s) = horarioDoTurno(turno);
                final r = n.coletar(
                  TurmaEscolar(
                    id: n.novoId(escolaId),
                    escolaId: escolaId,
                    nome: '$serie ${letra.text.trim().toUpperCase()}',
                    etapa: etapa,
                    turno: turno,
                    professorRegente: '',
                    qtdAlunos: 0,
                    capacidade: capacidade,
                    frequenciaMedia: 0,
                    anoLetivo: _ano,
                    dependenciaId: sala,
                    horaEntrada: e,
                    horaSaida: s,
                    inicio: DateTime(_ano, 2, 2),
                    fim: semestral
                        ? DateTime(_ano, 7, 6)
                        : DateTime(_ano, 12, 18),
                    semestral: semestral,
                    multisseriada: multi,
                    seriesMulti: {if (multi) ...multiSeries, serie},
                    definitiva: false,
                  ),
                );
                if (r == null) {
                  Navigator.pop(ctx);
                  _avisar(context, 'Turma coletada');
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Coletar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinhaTurma extends ConsumerWidget {
  const _LinhaTurma({required this.t, required this.salas});
  final TurmaEscolar t;
  final List<Dependencia> salas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sala = salas.where((s) => s.id == t.dependenciaId).firstOrNull;
    final ativos = _ativosNa(ref, t.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardGestao(
        onTap: () => context.push('/turmas/${t.id}'),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.nome,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    [
                      '${t.turno} ${t.horaEntrada}–${t.horaSaida}',
                      sala?.nome ?? 'sem sala',
                      '$ativos/${t.capacidade} alunos',
                      if (t.codigoCadastro.isNotEmpty) 'nº ${t.codigoCadastro}',
                    ].join(' · '),
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      EtiquetaGestao(
                        t.definitiva ? 'Lista definitiva' : 'Lista provisória',
                        cor: t.definitiva
                            ? CorGestao.primary
                            : CorGestao.warning,
                      ),
                      if (t.multisseriada)
                        const EtiquetaGestao(
                          'Multisseriada',
                          cor: CorGestao.roxo,
                        ),
                      if (t.semestral)
                        const EtiquetaGestao('Semestral', cor: CorGestao.ciano),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Switch(
                  value: t.autorizada,
                  onChanged: (v) {
                    ref.read(turmasRedeProvider.notifier).autorizar(t.id, v);
                    _avisar(
                      context,
                      v ? '${t.nome} autorizada' : '${t.nome} desautorizada',
                    );
                  },
                ),
                Text(
                  t.autorizada ? 'Autorizada' : 'Não autorizada',
                  style: TextStyle(
                    fontSize: 11,
                    color: t.autorizada ? CorGestao.success : CorGestao.danger,
                  ),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Excluir turma',
              onPressed: () {
                final erro = ref
                    .read(turmasRedeProvider.notifier)
                    .excluir(t.id);
                _avisar(context, erro ?? 'Turma excluída');
              },
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

// ── lista da turma ───────────────────────────────────────────────────────

/// Série de cada aluno nas turmas multisseriadas (item 454).
class SerieDoAlunoNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => const {};

  void definir(String alunoId, String serie) =>
      state = {...state, alunoId: serie};
}

final serieDoAlunoProvider =
    NotifierProvider<SerieDoAlunoNotifier, Map<String, String>>(
      SerieDoAlunoNotifier.new,
    );

/// Lista da sala (itens 460 a 466, 476 e 479).
class ListaTurmaScreen extends ConsumerWidget {
  const ListaTurmaScreen({super.key, required this.turmaId});
  final String turmaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = turmaPorId(ref.watch(turmasProvider), turmaId);
    if (t == null) {
      return const PaginaGestao(
        titulo: 'Turma não encontrada',
        voltar: true,
        children: [VazioGestao(titulo: 'Turma não encontrada')],
      );
    }
    final escola = escolaPorId(ref.watch(escolasRedeProvider), t.escolaId);
    final sala = ref
        .watch(dependenciasProvider)
        .where((s) => s.id == t.dependenciaId)
        .firstOrNull;
    final lista = ref.watch(listaDaTurmaProvider(t.id));
    final saidas = [
      for (final m in ref.watch(matriculasRedeProvider))
        if (m.turmaId == t.id && !m.ativa) m,
    ];
    final alunosRede = ref.watch(alunosRedeProvider);
    final series = ref.watch(serieDoAlunoProvider);
    final mesmaSerie = [
      for (final x in ref.watch(turmasRedeProvider))
        if (x.id != t.id &&
            x.escolaId == t.escolaId &&
            x.anoLetivo == t.anoLetivo &&
            (x.serie == t.serie || x.seriesMulti.contains(t.serie)))
          x,
    ];

    void reordenar(int de, int para) {
      final ids = [for (final a in lista) a.id];
      final id = ids.removeAt(de);
      ids.insert(para, id);
      ref.read(ordemChamadaProvider.notifier).definir(t.id, ids);
    }

    return PaginaGestao(
      titulo: t.nome,
      subtitulo: '${escola?.nome ?? ''} · ${t.anoLetivo}',
      voltar: true,
      acoes: [
        if (!t.definitiva) ...[
          OutlinedButton.icon(
            onPressed: () {
              final ids = [
                for (final a in [
                  ...lista,
                ]..sort((x, y) => x.nome.compareTo(y.nome)))
                  a.id,
              ];
              ref.read(ordemChamadaProvider.notifier).definir(t.id, ids);
              _avisar(context, 'Lista em ordem alfabética');
            },
            icon: const Icon(Icons.sort_by_alpha_rounded, size: 18),
            label: const Text('Ordem alfabética'),
          ),
          FilledButton.icon(
            onPressed: () {
              ref.read(turmasRedeProvider.notifier).tornarDefinitiva(t.id);
              _avisar(
                context,
                'Lista definitiva: a numeração vale para o diário',
              );
            },
            icon: const Icon(Icons.lock_rounded, size: 18),
            label: const Text('Tornar definitiva'),
          ),
        ] else
          FilledButton.icon(
            onPressed: lista.isEmpty
                ? null
                : () => _coletiva(context, ref, t, lista),
            icon: const Icon(Icons.group_add_rounded, size: 18),
            label: Text('Matrícula coletiva ${t.anoLetivo + 1}'),
          ),
      ],
      children: [
        CardGestao(
          child: Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _Info(
                'Unidade',
                '${escola?.nome ?? ''}${(escola?.codigoInep ?? '').isEmpty ? '' : ' (${escola!.codigoInep})'}',
              ),
              _Info('Nível / série', '${t.etapa.curto} · ${t.serie}'),
              _Info('Período', '${t.turno} ${t.horaEntrada}–${t.horaSaida}'),
              _Info(
                'Nº no cadastro',
                t.codigoCadastro.isEmpty ? '—' : t.codigoCadastro,
              ),
              _Info('Sala', sala?.nome ?? '—'),
              _Info('Matriculados', '${lista.length}/${t.capacidade}'),
              _Info('Ano letivo', '${t.anoLetivo}'),
              _Info(
                'Atendimento',
                t.inicio == null
                    ? '—'
                    : '${fmtData(t.inicio!)} a ${fmtData(t.fim ?? t.inicio!)}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            EtiquetaGestao(
              t.definitiva
                  ? 'Lista definitiva (período ativo)'
                  : 'Lista provisória (em formação)',
              cor: t.definitiva ? CorGestao.primary : CorGestao.warning,
            ),
            if (!t.autorizada)
              const EtiquetaGestao(
                'Turma não autorizada',
                cor: CorGestao.danger,
              ),
          ],
        ),
        TituloSecao(
          'Alunos (${lista.length})',
          subtitulo: 'Arraste pra mudar a ordem; o número de chamada acompanha',
        ),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum aluno nesta turma',
            icone: Icons.people_outline_rounded,
          )
        else
          CardGestao(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: reordenar,
              children: [
                for (final (i, a) in lista.indexed)
                  ListTile(
                    key: ValueKey(a.id),
                    leading: ReorderableDragStartListener(
                      index: i,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: CorGestao.primarySoft,
                        child: Text(
                          '${i + 1}'.padLeft(2, '0'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: CorGestao.primary,
                          ),
                        ),
                      ),
                    ),
                    title: Text(
                      a.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      [
                        a.dataNascimento,
                        if (a.ra.isNotEmpty) 'RA ${a.ra}',
                        'Ativo',
                        if (t.multisseriada) series[a.id] ?? 'série a definir',
                      ].join(' · '),
                    ),
                    onTap: () => context.push('/alunos/${a.id}'),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Ações',
                      onSelected: (v) => switch (v) {
                        'trocar' || 'remanejar' => _remanejar(
                          context,
                          ref,
                          a,
                          t,
                          mesmaSerie,
                          comDatas: v == 'remanejar',
                        ),
                        'baixa' => _baixa(context, ref, a),
                        'nao' => _naoCompareceu(context, ref, a),
                        'serie' => _serie(context, ref, a, t),
                        _ => null,
                      },
                      itemBuilder: (_) => [
                        if (!t.definitiva) ...[
                          const PopupMenuItem(
                            value: 'trocar',
                            child: Text('Trocar de turma'),
                          ),
                          const PopupMenuItem(
                            value: 'nao',
                            child: Text('Não compareceu (excluir)'),
                          ),
                        ] else ...[
                          const PopupMenuItem(
                            value: 'remanejar',
                            child: Text('Remanejar'),
                          ),
                          const PopupMenuItem(
                            value: 'baixa',
                            child: Text('Dar baixa'),
                          ),
                        ],
                        if (t.multisseriada)
                          const PopupMenuItem(
                            value: 'serie',
                            child: Text('Série que frequenta'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (saidas.isNotEmpty) ...[
          TituloSecao('Saíram da turma (${saidas.length})'),
          CardGestao(
            child: Column(
              children: [
                for (final m in saidas)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      alunoPorId(alunosRede, m.alunoId)?.nome ?? m.alunoId,
                    ),
                    subtitle: Text(
                      [
                        m.situacao.rotulo,
                        if (m.dataSaida != null) fmtData(m.dataSaida!),
                        if (m.motivoSaida.isNotEmpty) m.motivoSaida,
                        if (m.destino.isNotEmpty) 'para ${m.destino}',
                      ].join(' · '),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _remanejar(
    BuildContext context,
    WidgetRef ref,
    AlunoEscolar a,
    TurmaEscolar t,
    List<TurmaEscolar> opcoes, {
    required bool comDatas,
  }) async {
    if (opcoes.isEmpty) {
      _avisar(context, 'Não há outra turma de ${t.serie} nesta unidade');
      return;
    }
    var destino = opcoes.first.id;
    DateTime? saida = comDatas ? null : DateTime.now();
    DateTime? entrada = comDatas ? null : DateTime.now();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(
            comDatas ? 'Remanejar ${a.nome}' : 'Trocar ${a.nome} de turma',
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: destino,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Turma de destino (${t.serie})',
                  ),
                  items: [
                    for (final o in opcoes)
                      DropdownMenuItem(
                        value: o.id,
                        child: Text('${o.nome} · ${o.turno}'),
                      ),
                  ],
                  onChanged: (v) => set(() => destino = v ?? destino),
                ),
                if (comDatas) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await _escolherData(
                        ctx,
                        'Saída da turma atual',
                      );
                      if (d != null) set(() => saida = d);
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(
                      saida == null
                          ? 'Data de saída *'
                          : 'Saída: ${fmtData(saida!)}',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await _escolherData(
                        ctx,
                        'Entrada na nova turma',
                      );
                      if (d != null) set(() => entrada = d);
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: Text(
                      entrada == null
                          ? 'Data de entrada *'
                          : 'Entrada: ${fmtData(entrada!)}',
                    ),
                  ),
                ],
                if (erro != null) ...[
                  const SizedBox(height: 10),
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
                ],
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
                if (saida == null || entrada == null) {
                  set(() => erro = 'Informe as datas de saída e de entrada');
                  return;
                }
                final r = ref
                    .read(remanejamentosProvider.notifier)
                    .remanejar(
                      alunoId: a.id,
                      paraTurmaId: destino,
                      saida: saida!,
                      entrada: entrada!,
                    );
                if (r == null) {
                  Navigator.pop(ctx);
                  _avisar(context, '${a.nome} foi para outra turma');
                } else {
                  set(() => erro = r);
                }
              },
              child: Text(comDatas ? 'Remanejar' : 'Trocar'),
            ),
          ],
        ),
      ),
    );
  }

  Matricula? _matricula(WidgetRef ref, AlunoEscolar a) => ref
      .read(matriculasRedeProvider)
      .where((m) => m.alunoId == a.id && m.ativa)
      .firstOrNull;

  Future<void> _naoCompareceu(
    BuildContext context,
    WidgetRef ref,
    AlunoEscolar a,
  ) async {
    final m = _matricula(ref, a);
    if (m == null) return;
    ref
        .read(matriculasRedeProvider.notifier)
        .encerrar(
          m.id,
          SituacaoMatricula.naoComparecimento,
          'Não compareceu no início das aulas',
        );
    _avisar(context, '${a.nome} saiu da lista provisória');
  }

  /// Baixa na lista definitiva (item 465).
  Future<void> _baixa(
    BuildContext context,
    WidgetRef ref,
    AlunoEscolar a,
  ) async {
    final m = _matricula(ref, a);
    if (m == null) return;
    var tipo = SituacaoMatricula.transferida;
    final motivo = TextEditingController();
    final destino = TextEditingController();
    DateTime? data;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Baixa de ${a.nome}'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioGroup<SituacaoMatricula>(
                  groupValue: tipo,
                  onChanged: (v) => set(() => tipo = v ?? tipo),
                  child: Column(
                    children: [
                      for (final s in const [
                        SituacaoMatricula.transferida,
                        SituacaoMatricula.abandono,
                        SituacaoMatricula.naoComparecimento,
                        SituacaoMatricula.falecimento,
                      ])
                        RadioListTile<SituacaoMatricula>(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            s == SituacaoMatricula.transferida
                                ? 'Transferência'
                                : s.rotulo,
                          ),
                          value: s,
                        ),
                    ],
                  ),
                ),
                if (tipo == SituacaoMatricula.transferida) ...[
                  TextField(
                    controller: motivo,
                    decoration: const InputDecoration(labelText: 'Motivo *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: destino,
                    decoration: const InputDecoration(
                      labelText: 'Para onde vai *',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await _escolherData(ctx, 'Data da baixa');
                    if (d != null) set(() => data = d);
                  },
                  icon: const Icon(Icons.event_rounded),
                  label: Text(data == null ? 'Data *' : fmtData(data!)),
                ),
                if (erro != null) ...[
                  const SizedBox(height: 8),
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
                ],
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
                final transf = tipo == SituacaoMatricula.transferida;
                if (data == null ||
                    (transf &&
                        (motivo.text.trim().isEmpty ||
                            destino.text.trim().isEmpty))) {
                  set(
                    () => erro = transf
                        ? 'Informe motivo, destino e data'
                        : 'Informe a data',
                  );
                  return;
                }
                final n = ref.read(matriculasRedeProvider.notifier);
                if (transf) {
                  n.transferir(
                    id: m.id,
                    destinoExterno: destino.text.trim(),
                    motivo: motivo.text.trim(),
                    data: data,
                  );
                } else {
                  n.encerrar(m.id, tipo, tipo.rotulo, data: data);
                }
                Navigator.pop(ctx);
                _avisar(context, 'Baixa registrada');
              },
              child: const Text('Dar baixa'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _serie(
    BuildContext context,
    WidgetRef ref,
    AlunoEscolar a,
    TurmaEscolar t,
  ) async {
    final s = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Série que o aluno frequenta'),
        children: [
          for (final x in t.seriesMulti)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, x),
              child: Text(x),
            ),
        ],
      ),
    );
    if (s != null) ref.read(serieDoAlunoProvider.notifier).definir(a.id, s);
  }

  /// Matrícula coletiva pro ano seguinte (item 479).
  Future<void> _coletiva(
    BuildContext context,
    WidgetRef ref,
    TurmaEscolar t,
    List<AlunoEscolar> lista,
  ) async {
    final destinos = [
      for (final x in ref.read(turmasRedeProvider))
        if (x.escolaId == t.escolaId &&
            x.anoLetivo == t.anoLetivo + 1 &&
            x.autorizada)
          x,
    ];
    if (destinos.isEmpty) {
      _avisar(
        context,
        'Colete e autorize as turmas de ${t.anoLetivo + 1} desta unidade antes da matrícula coletiva',
      );
      return;
    }
    var destino = destinos.first.id;
    final escolhidos = {for (final a in lista) a.id};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Matrícula coletiva — ${t.anoLetivo + 1}'),
          content: SizedBox(
            width: 460,
            height: 420,
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: destino,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Turma de destino',
                  ),
                  items: [
                    for (final d in destinos)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text('${d.nome} · ${d.turno}'),
                      ),
                  ],
                  onChanged: (v) => set(() => destino = v ?? destino),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final a in lista)
                        CheckboxListTile(
                          dense: true,
                          title: Text(a.nome),
                          value: escolhidos.contains(a.id),
                          onChanged: (v) => set(
                            () => v == true
                                ? escolhidos.add(a.id)
                                : escolhidos.remove(a.id),
                          ),
                        ),
                    ],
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
              onPressed: escolhidos.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text('Matricular ${escolhidos.length}'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final n = ref
        .read(turmasRedeProvider.notifier)
        .matriculaColetiva(
          alunos: escolhidos.toList(),
          turmaDestinoId: destino,
        );
    _avisar(context, '$n matrícula(s) criada(s) para ${t.anoLetivo + 1}');
  }
}

class _Info extends StatelessWidget {
  const _Info(this.rotulo, this.valor);
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        rotulo,
        style: const TextStyle(fontSize: 12, color: CorGestao.textSecondary),
      ),
      Text(valor, style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  );
}

// ── bairros e logradouros ────────────────────────────────────────────────

/// Cadastro e consulta de bairros e logradouros (itens 901 a 904).
class EnderecosScreen extends ConsumerStatefulWidget {
  const EnderecosScreen({super.key});

  @override
  ConsumerState<EnderecosScreen> createState() => _EnderecosState();
}

class _EnderecosState extends ConsumerState<EnderecosScreen> {
  var _busca = '';

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(enderecosProvider);
    final b = _busca.toLowerCase();
    final bairros = [
      for (final x in e.bairros)
        if (x.toLowerCase().contains(b)) x,
    ]..sort();
    final ruas = [
      for (final r in e.ruas)
        if ('${r.nome} ${r.bairro} ${r.cep}'.toLowerCase().contains(b)) r,
    ]..sort((x, y) => x.nome.compareTo(y.nome));
    return PaginaGestao(
      titulo: 'Bairros e logradouros',
      subtitulo: 'Guararapes/SP · base inicial do ViaCEP',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => _novoBairro(context),
          icon: const Icon(Icons.add_location_alt_outlined, size: 18),
          label: const Text('Novo bairro'),
        ),
        FilledButton.icon(
          onPressed: () => _novaRua(context, e.bairros),
          icon: const Icon(Icons.add_road_rounded, size: 18),
          label: const Text('Novo logradouro'),
        ),
      ],
      children: [
        TextField(
          onChanged: (v) => setState(() => _busca = v.trim()),
          decoration: const InputDecoration(
            hintText: 'Buscar bairro, rua ou CEP',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        TituloSecao('Bairros (${bairros.length})'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final x in bairros) Chip(label: Text(x))],
        ),
        TituloSecao('Logradouros (${ruas.length})'),
        CardGestao(
          child: Column(
            children: [
              for (final r in ruas)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.signpost_outlined),
                  title: Text(r.nome),
                  subtitle: Text('${r.bairro} · CEP ${r.cep}'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _novoBairro(BuildContext context) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo bairro'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nome do bairro *'),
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
    if (ok != true || !context.mounted) return;
    final novo = ref.read(enderecosProvider.notifier).novoBairro(c.text);
    _avisar(
      context,
      novo ? 'Bairro cadastrado' : 'Esse bairro já existe ou o nome está vazio',
    );
  }

  Future<void> _novaRua(BuildContext context, Set<String> bairros) async {
    final nome = TextEditingController();
    final cep = TextEditingController();
    String? bairro = bairros.isEmpty ? null : (bairros.toList()..sort()).first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Novo logradouro'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(
                    labelText: 'Logradouro *',
                    hintText: 'Rua, avenida…',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cep,
                  decoration: const InputDecoration(labelText: 'CEP'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: bairro,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bairro'),
                  items: [
                    for (final b in bairros.toList()..sort())
                      DropdownMenuItem(
                        value: b,
                        child: Text(b, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => bairro = v),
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
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final novo = ref
        .read(enderecosProvider.notifier)
        .novaRua(
          Logradouro(
            cep: cep.text.trim(),
            nome: nome.text.trim(),
            bairro: bairro ?? '',
          ),
        );
    _avisar(
      context,
      novo ? 'Logradouro cadastrado' : 'Logradouro já existe ou sem nome',
    );
  }
}
