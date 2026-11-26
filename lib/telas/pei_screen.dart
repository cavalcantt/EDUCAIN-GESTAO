import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart';
import '../dados/diario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/pei_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

Color corStatus(StatusPei s) => switch (s) {
  StatusPei.pendente => CorGestao.warning,
  StatusPei.aprovado => CorGestao.success,
  StatusPei.recusado => CorGestao.danger,
  StatusPei.invalidado => CorGestao.textSecondary,
};

String rotuloPeriodo(TipoPei t, int p) => '$pº ${t.periodo}';

Future<void> imprimirPei(WidgetRef ref, RegistroPei r) async {
  final a = alunoPorId(ref.read(alunosRedeProvider), r.alunoId);
  final t = turmaPorId(ref.read(turmasRedeProvider), r.turmaId);
  final e = escolaPorId(ref.read(escolasRedeProvider), r.escolaId);
  final b = await gerarPdfDocumento(
    orgao: orgaoEducacao,
    unidade: e?.nome ?? '',
    titulo:
        'PEI — ${r.tipo.rotulo} — ${rotuloPeriodo(r.tipo, r.periodo)} ${r.anoLetivo}',
    texto:
        'Aluno(a): ${a?.nome ?? ''} · RA ${a?.ra ?? ''} · Matrícula ${r.matricula}\n'
        'Turma: ${t?.nome ?? ''} · Disciplina: ${r.disciplina} · Professor(a): ${r.professor}',
    campos: [
      for (final c in camposDo(r.tipo)) (c, r.campos[c] ?? ''),
      (
        'Coordenação',
        '${r.coordenacao.status.rotulo}${r.coordenacao.comentario.isEmpty ? '' : ' — ${r.coordenacao.comentario}'}',
      ),
      (
        'Supervisão',
        '${r.supervisao.status.rotulo}${r.supervisao.comentario.isEmpty ? '' : ' — ${r.supervisao.comentario}'}',
      ),
    ],
    assinaturas: const ['Professor(a)', 'Coordenação', 'Supervisão'],
    emitidoEm: DateTime.now(),
  );
  baixarArquivo(
    b,
    'pei-${r.tipo.name}-${r.periodo}-${r.alunoId}.pdf',
    'application/pdf',
  );
}

// ── tela principal ───────────────────────────────────────────────────────

class PeiScreen extends ConsumerStatefulWidget {
  const PeiScreen({super.key});

  @override
  ConsumerState<PeiScreen> createState() => _PeiState();
}

class _PeiState extends ConsumerState<PeiScreen> {
  late int _ano = ref.read(hojeGestaoProvider).year;
  var _tipo = TipoPei.planejamento;
  String? _escola;
  String? _turma;
  String? _turno;
  String? _disciplina;
  var _periodo = 1;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final peis = [
      for (final r in ref.watch(peiProvider))
        if (!r.excluido && r.anoLetivo == _ano && r.tipo == _tipo) r,
    ];
    return PaginaGestao(
      titulo: 'PEI — Plano Educacional Individualizado',
      subtitulo: u.ehProfessor
          ? 'Preencha o planejamento e a avaliação dos alunos elegíveis'
          : u.ehCoordenacao || !u.daRede
          ? 'Validação da coordenação'
          : 'Validação final da supervisão',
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
            for (final a in {
              _ano,
              ref.watch(hojeGestaoProvider).year - 1,
            }.toList()..sort())
              ChoiceChip(
                label: Text('$a'),
                selected: a == _ano,
                onSelected: (_) => setState(() => _ano = a),
              ),
            SegmentedButton<TipoPei>(
              segments: [
                for (final t in TipoPei.values)
                  ButtonSegment(value: t, label: Text(t.rotulo)),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() {
                _tipo = s.first;
                _periodo = 1;
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (u.ehProfessor)
          _professor(peis)
        else if (u.daRede && _escola == null)
          _escolas(peis)
        else
          _unidade(u.escolaId ?? _escola!, peis, supervisao: u.daRede),
        const SizedBox(height: 32),
      ],
    );
  }

  // professor: turma → período → alunos elegíveis (itens 248 a 258)
  Widget _professor(List<RegistroPei> peis) {
    final turmas = [
      for (final t in ref.watch(turmasDoDiarioProvider))
        if (t.anoLetivo == _ano) t,
    ];
    if (turmas.isEmpty) {
      return const VazioGestao(
        titulo: 'Sem turmas neste ano',
        icone: Icons.class_outlined,
      );
    }
    final t = turmas.where((x) => x.id == _turma).firstOrNull ?? turmas.first;
    final lista = ref.watch(listaDaTurmaProvider(t.id));
    final mats = ref.watch(matriculasRedeProvider);
    final cal = ref
        .watch(calendariosRedeProvider)
        .where((c) => c.escolaId == t.escolaId && c.ano == t.anoLetivo)
        .firstOrNull;
    final datas = cal == null ? null : datasDoPeriodo(cal, _tipo, _periodo);
    final u = ref.watch(usuarioGestaoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final x in turmas)
              ChoiceChip(
                label: Text(x.nome),
                selected: x.id == t.id,
                onSelected: (_) => setState(() => _turma = x.id),
              ),
            const SizedBox(width: 12),
            for (var p = 1; p <= _tipo.periodos; p++)
              ChoiceChip(
                label: Text(_periodo == p ? rotuloPeriodo(_tipo, p) : '$pº'),
                selected: p == _periodo,
                onSelected: (_) => setState(() => _periodo = p),
              ),
          ],
        ),
        if (datas != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${fmtData(datas.inicio)} a ${fmtData(datas.fim)}',
              style: const TextStyle(color: CorGestao.textSecondary),
            ),
          ),
        const TituloSecao(
          'Alunos elegíveis',
          subtitulo: 'Com deficiência, transtorno ou AEE cadastrado e matrícula no período',
        ),
        CardGestao(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (i, a) in lista.indexed)
                if (elegivelPei(a))
                  () {
                    final m = mats
                        .where((x) => x.alunoId == a.id && x.anoLetivo == _ano)
                        .firstOrNull;
                    final ok = elegivelNoPeriodo(m, datas);
                    final r = peis
                        .where(
                          (x) =>
                              x.alunoId == a.id &&
                              x.periodo == _periodo &&
                              x.professor == u.nome,
                        )
                        .firstOrNull;
                    return ListTile(
                      enabled: ok,
                      leading: CircleAvatar(
                        radius: 15,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      title: Text(a.nome),
                      subtitle: Text(
                        [
                          if (a.ra.isNotEmpty) 'RA ${a.ra}',
                          m == null
                              ? 'sem matrícula'
                              : '${m.situacao.rotulo} desde ${fmtData(m.data)}${m.dataSaida == null ? '' : ' até ${fmtData(m.dataSaida!)}'}',
                          if (!ok) 'fora do período',
                          if (r != null)
                            'coordenação: ${r.coordenacao.status.rotulo}',
                          if (r != null &&
                              (r.coordenacao.comentario.isNotEmpty ||
                                  r.supervisao.comentario.isNotEmpty))
                            'tem comentário',
                        ].join(' · '),
                      ),
                      trailing: r == null
                          ? const Icon(Icons.add_circle_outline_rounded)
                          : EtiquetaGestao(
                              r.coordenacao.status.rotulo,
                              cor: corStatus(r.coordenacao.status),
                            ),
                      onTap: ok
                          ? () => context.push(
                              '/pei/registro?tipo=${_tipo.name}&turma=${t.id}&aluno=${a.id}&per=$_periodo',
                            )
                          : null,
                    );
                  }(),
              if (!lista.any(elegivelPei))
                const ListTile(
                  title: Text('Nenhum aluno elegível nesta turma.'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // supervisão: escolas com pendências (itens 297 a 299)
  Widget _escolas(List<RegistroPei> peis) {
    final escolas = ref.watch(escolasRedeProvider);
    final comTurma = {
      for (final t in ref.watch(turmasRedeProvider))
        if (t.anoLetivo == _ano) t.escolaId,
    };
    return Column(
      children: [
        for (final e in escolas)
          if (comTurma.contains(e.id))
            () {
              final dela = [
                for (final r in ref.watch(peiProvider))
                  if (r.escolaId == e.id && r.anoLetivo == _ano && !r.excluido)
                    r,
              ];
              final plan = dela
                  .where(
                    (r) =>
                        r.tipo == TipoPei.planejamento && r.pendenteSupervisao,
                  )
                  .length;
              final aval = dela
                  .where(
                    (r) => r.tipo == TipoPei.avaliacao && r.pendenteSupervisao,
                  )
                  .length;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardGestao(
                  onTap: () => setState(() => _escola = e.id),
                  icone: Icons.school_rounded,
                  titulo: e.nome,
                  subtitulo: '${dela.length} PEIs no ano',
                  child: Wrap(
                    spacing: 8,
                    children: [
                      EtiquetaGestao(
                        'Planejamento: $plan pendente(s)',
                        cor: plan > 0 ? CorGestao.warning : CorGestao.success,
                      ),
                      EtiquetaGestao(
                        'Avaliação: $aval pendente(s)',
                        cor: aval > 0 ? CorGestao.warning : CorGestao.success,
                      ),
                    ],
                  ),
                ),
              );
            }(),
      ],
    );
  }

  // coordenação (279 a 294) e supervisão dentro da escola (300 a 313)
  Widget _unidade(
    String escolaId,
    List<RegistroPei> peis, {
    required bool supervisao,
  }) {
    final turmas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == escolaId &&
            t.anoLetivo == _ano &&
            (_turno == null || t.turno == _turno))
          t,
    ];
    final daEscola = [
      for (final r in peis)
        if (r.escolaId == escolaId) r,
    ];
    bool pendente(RegistroPei r) => supervisao
        ? r.pendenteSupervisao
        : r.coordenacao.status == StatusPei.pendente;
    final t = turmas.where((x) => x.id == _turma).firstOrNull;
    final daTurma = t == null
        ? <RegistroPei>[]
        : [
            for (final r in daEscola)
              if (r.turmaId == t.id) r,
          ];
    final disciplinas = {for (final r in daTurma) r.disciplina}.toList()
      ..sort();
    final lista =
        [
          for (final r in daTurma)
            if (_disciplina == null || r.disciplina == _disciplina) r,
        ]..sort(
          (a, b) =>
              '${a.alunoId}${a.periodo}'.compareTo('${b.alunoId}${b.periodo}'),
        );
    final alunos = ref.watch(alunosRedeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (supervisao)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _escola = null;
                _turma = null;
              }),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(
                escolaPorId(ref.watch(escolasRedeProvider), escolaId)?.nome ??
                    '',
              ),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final turno in const [
              null,
              'Manhã',
              'Tarde',
              'Integral',
              'Noite',
            ])
              ChoiceChip(
                label: Text(turno ?? 'Todos os turnos'),
                selected: _turno == turno,
                onSelected: (_) => setState(() => _turno = turno),
              ),
          ],
        ),
        const TituloSecao('Turmas'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final x in turmas)
              () {
                final n = daEscola
                    .where((r) => r.turmaId == x.id && pendente(r))
                    .length;
                return SizedBox(
                  width: 220,
                  child: CardGestao(
                    onTap: () => setState(() {
                      _turma = x.id;
                      _disciplina = null;
                    }),
                    titulo: x.nome,
                    subtitulo: x.turno,
                    icone: x.id == _turma
                        ? Icons.check_circle_rounded
                        : Icons.class_outlined,
                    child: EtiquetaGestao(
                      '$n pendente(s)',
                      cor: n > 0 ? CorGestao.warning : CorGestao.success,
                    ),
                  ),
                );
              }(),
          ],
        ),
        if (t != null) ...[
          TituloSecao(
            'PEIs de ${t.nome}',
            subtitulo: '${_tipo.rotulo} · ${daTurma.length} registro(s)',
          ),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Todas as disciplinas'),
                selected: _disciplina == null,
                onSelected: (_) => setState(() => _disciplina = null),
              ),
              for (final d in disciplinas)
                ChoiceChip(
                  label: Text(d),
                  selected: _disciplina == d,
                  onSelected: (_) => setState(() => _disciplina = d),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (lista.isEmpty)
            const Text(
              'Nenhum PEI preenchido nesta turma.',
              style: TextStyle(color: CorGestao.textSecondary),
            )
          else
            for (final r in lista)
              _LinhaPei(
                r: r,
                aluno: alunoPorId(alunos, r.alunoId),
                supervisao: supervisao,
              ),
        ],
      ],
    );
  }
}

class _LinhaPei extends ConsumerWidget {
  const _LinhaPei({
    required this.r,
    required this.aluno,
    required this.supervisao,
  });
  final RegistroPei r;
  final AlunoEscolar? aluno;
  final bool supervisao;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(peiProvider.notifier);
    Future<void> agir(StatusPei s) async {
      String comentario = '';
      if (s == StatusPei.recusado || s == StatusPei.invalidado) {
        final c = TextEditingController();
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              '${s == StatusPei.recusado ? (supervisao ? 'Reprovar' : 'Recusar') : 'Invalidar'} PEI',
            ),
            content: SizedBox(
              width: 420,
              child: TextField(
                controller: c,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Comentário *'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirmar'),
              ),
            ],
          ),
        );
        if (ok != true) return;
        comentario = c.text;
      }
      final erro = supervisao
          ? n.supervisionar(r.id, s, comentario: comentario)
          : n.coordenar(r.id, s, comentario: comentario);
      if (context.mounted) {
        _avisar(context, erro ?? 'PEI ${s.rotulo.toLowerCase()}');
      }
    }

    final pode = supervisao
        ? r.coordenacao.status != StatusPei.pendente
        : r.coordenacao.status == StatusPei.pendente;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardGestao(
        titulo:
            '${aluno?.nome ?? r.alunoId} · ${rotuloPeriodo(r.tipo, r.periodo)}',
        subtitulo:
            '${r.disciplina} · ${r.professor} · alterado em ${fmtData(r.alteradoEm)}',
        acao: PopupMenuButton<String>(
          tooltip: 'Mais',
          onSelected: (v) async {
            if (v == 'imprimir') await imprimirPei(ref, r);
            if (v == 'historico' && context.mounted) {
              mostrarHistoricoPei(context, r);
            }
            if (v == 'comentar' && context.mounted) {
              final c = TextEditingController(
                text: supervisao
                    ? r.supervisao.comentario
                    : r.coordenacao.comentario,
              );
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Comentário para o professor'),
                  content: SizedBox(
                    width: 420,
                    child: TextField(controller: c, minLines: 3, maxLines: 5),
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
              if (ok == true) {
                supervisao
                    ? n.comentarSupervisao(r.id, c.text)
                    : n.comentarCoordenacao(r.id, c.text);
              }
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'imprimir', child: Text('Imprimir')),
            PopupMenuItem(value: 'comentar', child: Text('Comentar')),
            PopupMenuItem(value: 'historico', child: Text('Histórico')),
          ],
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EtiquetaGestao(
              'Coordenação: ${r.coordenacao.status.rotulo}',
              cor: corStatus(r.coordenacao.status),
            ),
            EtiquetaGestao(
              'Supervisão: ${r.supervisao.status.rotulo}',
              cor: corStatus(r.supervisao.status),
            ),
            if (r.coordenacao.comentario.isNotEmpty)
              Text(
                'Coord.: ${r.coordenacao.comentario}',
                style: const TextStyle(color: CorGestao.textSecondary),
              ),
            if (r.supervisao.comentario.isNotEmpty)
              Text(
                'Superv.: ${r.supervisao.comentario}',
                style: const TextStyle(color: CorGestao.textSecondary),
              ),
            if (pode) ...[
              FilledButton.tonal(
                onPressed: () => agir(StatusPei.aprovado),
                child: const Text('Aprovar'),
              ),
              OutlinedButton(
                onPressed: () => agir(StatusPei.recusado),
                child: Text(supervisao ? 'Reprovar' : 'Recusar'),
              ),
              OutlinedButton(
                onPressed: () => agir(StatusPei.invalidado),
                child: const Text('Invalidar'),
              ),
            ] else if (supervisao)
              const Text(
                'Aguardando a coordenação',
                style: TextStyle(color: CorGestao.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

void mostrarHistoricoPei(
  BuildContext context,
  RegistroPei r,
) => showDialog<void>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: const Text('Histórico do PEI'),
    content: SizedBox(
      width: 460,
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final e in r.historico.reversed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${e.acao} — ${e.usuario}'),
              subtitle: Text(
                '${fmtData(e.em)} ${e.em.hour.toString().padLeft(2, '0')}:${e.em.minute.toString().padLeft(2, '0')}'
                '${e.comentario.isEmpty ? '' : ' · ${e.comentario}'} · ${e.campos.length} campo(s) preenchido(s)',
              ),
            ),
        ],
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Fechar'),
      ),
    ],
  ),
);

// ── editor do professor (245, 256 a 275) ────────────────────────────────

class PeiRegistroScreen extends ConsumerStatefulWidget {
  const PeiRegistroScreen({
    super.key,
    required this.tipo,
    required this.turmaId,
    required this.alunoId,
    required this.periodo,
  });
  final TipoPei tipo;
  final String turmaId;
  final String alunoId;
  final int periodo;

  @override
  ConsumerState<PeiRegistroScreen> createState() => _PeiRegistroState();
}

class _PeiRegistroState extends ConsumerState<PeiRegistroScreen> {
  late final Map<String, TextEditingController> _c;
  var _disciplina = 'Polivalente';
  var _iniciou = false;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final t = turmaPorId(ref.watch(turmasDoDiarioProvider), widget.turmaId);
    final a = alunoPorId(ref.watch(alunosProvider), widget.alunoId);
    if (t == null || a == null || !elegivelPei(a)) {
      return const PaginaGestao(
        titulo: 'PEI',
        voltar: true,
        children: [VazioGestao(titulo: 'Aluno ou turma fora do seu acesso')],
      );
    }
    final n = ref.read(peiProvider.notifier);
    final r = n.doContexto(
      tipo: widget.tipo,
      alunoId: a.id,
      turmaId: t.id,
      professor: u.nome,
      ano: t.anoLetivo,
      periodo: widget.periodo,
      disciplina: _disciplina,
    );
    if (!_iniciou) {
      _iniciou = true;
      _c = {
        for (final k in camposDo(widget.tipo))
          k: TextEditingController(text: r?.campos[k] ?? ''),
      };
    }
    final m = ref
        .watch(matriculasRedeProvider)
        .where((x) => x.alunoId == a.id && x.anoLetivo == t.anoLetivo)
        .firstOrNull;
    final pode = r == null || r.editavelPeloProfessor;
    Map<String, String> campos() => {
      for (final MapEntry(key: k, value: c) in _c.entries)
        if (c.text.trim().isNotEmpty) k: c.text.trim(),
    };
    String? salvar() => n.salvar(
      tipo: widget.tipo,
      aluno: a,
      turma: t,
      disciplina: _disciplina,
      periodo: widget.periodo,
      matricula: m?.numero ?? a.matricula,
      campos: campos(),
    );

    return PaginaGestao(
      titulo:
          'PEI — ${widget.tipo.rotulo} · ${rotuloPeriodo(widget.tipo, widget.periodo)}',
      subtitulo: '${a.nome} · ${t.nome} · ${t.anoLetivo}',
      voltar: true,
      acoes: [
        if (r != null)
          OutlinedButton.icon(
            onPressed: () => imprimirPei(ref, r),
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Imprimir'),
          ),
        if (r != null)
          OutlinedButton.icon(
            onPressed: () => mostrarHistoricoPei(context, r),
            icon: const Icon(Icons.history_rounded, size: 18),
            label: const Text('Histórico'),
          ),
        if (r?.coordenacao.status == StatusPei.recusado)
          OutlinedButton.icon(
            onPressed: () {
              salvar();
              _avisar(
                context,
                n.reenviar(r!.id) ?? 'Reenviado para a coordenação',
              );
            },
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Reenviar para análise'),
          ),
        if (pode)
          FilledButton.icon(
            onPressed: () => _avisar(context, salvar() ?? 'PEI salvo'),
            icon: const Icon(Icons.save_rounded, size: 18),
            label: const Text('Salvar'),
          ),
      ],
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              'RA ${a.ra.isEmpty ? '—' : a.ra} · matrícula ${m?.numero ?? a.matricula} · ${[for (final d in a.deficiencias) d.rotulo].join(', ')}',
            ),
            if (r != null)
              EtiquetaGestao(
                'Coordenação: ${r.coordenacao.status.rotulo}',
                cor: corStatus(r.coordenacao.status),
              ),
            if (r != null)
              EtiquetaGestao(
                'Supervisão: ${r.supervisao.status.rotulo}',
                cor: corStatus(r.supervisao.status),
              ),
            if (!pode)
              const EtiquetaGestao(
                'Somente leitura',
                cor: CorGestao.danger,
                icone: Icons.lock_rounded,
              ),
          ],
        ),
        if (r != null &&
            (r.coordenacao.comentario.isNotEmpty ||
                r.supervisao.comentario.isNotEmpty)) ...[
          const SizedBox(height: 10),
          CardGestao(
            titulo: 'Comentários',
            icone: Icons.forum_outlined,
            corIcone: CorGestao.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (r.coordenacao.comentario.isNotEmpty)
                  Text('Coordenação: ${r.coordenacao.comentario}'),
                if (r.supervisao.comentario.isNotEmpty)
                  Text('Supervisão: ${r.supervisao.comentario}'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: 300,
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _disciplina,
            decoration: const InputDecoration(labelText: 'Disciplina'),
            items: [
              for (final d in ['Polivalente', ...componentesPolivalente])
                DropdownMenuItem(value: d, child: Text(d)),
            ],
            onChanged: r != null
                ? null
                : (v) => setState(() => _disciplina = v ?? _disciplina),
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: widget.tipo == TipoPei.planejamento
              ? 'Planejamento do bimestre'
              : 'Avaliação do semestre',
          subtitulo: 'Salva ao sair de cada campo',
          child: Column(
            children: [
              for (final MapEntry(key: k, value: c) in _c.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Focus(
                    onFocusChange: (temFoco) {
                      if (!temFoco && pode && campos().isNotEmpty) salvar();
                    },
                    child: TextField(
                      controller: c,
                      enabled: pode,
                      minLines: 2,
                      maxLines: 5,
                      decoration: InputDecoration(labelText: k),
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
