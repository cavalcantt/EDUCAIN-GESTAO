import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'cadastros_gestao.dart';

enum _Filtro {
  ativas('Ativas'),
  pendentes('Documentos pendentes'),
  transferidas('Transferidas'),
  encerradas('Abandono e canceladas'),
  todas('Todas');

  const _Filtro(this.rotulo);
  final String rotulo;

  bool aceita(Matricula m, AlunoEscolar? a) => switch (this) {
    ativas => m.ativa,
    pendentes => m.ativa && m.faltando(comLaudo: a?.temAee ?? false).isNotEmpty,
    transferidas => m.situacao == SituacaoMatricula.transferida,
    encerradas =>
      m.situacao == SituacaoMatricula.abandono ||
          m.situacao == SituacaoMatricula.cancelada,
    todas => true,
  };
}

Color corDaSituacao(SituacaoMatricula s) => switch (s) {
  SituacaoMatricula.ativa => CorGestao.success,
  SituacaoMatricula.transferida => CorGestao.ciano,
  SituacaoMatricula.abandono => CorGestao.danger,
  SituacaoMatricula.cancelada => CorGestao.textSecondary,
  SituacaoMatricula.concluida => CorGestao.primary,
  SituacaoMatricula.falecimento => CorGestao.textPrimary,
  SituacaoMatricula.naoComparecimento => CorGestao.warning,
};

/// Matrículas da unidade (secretaria escolar) ou da rede (Secretaria):
/// vagas por turma, movimentação e documentos que faltam.
class MatriculasScreen extends ConsumerStatefulWidget {
  const MatriculasScreen({super.key});

  @override
  ConsumerState<MatriculasScreen> createState() => _MatriculasScreenState();
}

class _MatriculasScreenState extends ConsumerState<MatriculasScreen> {
  var _filtro = _Filtro.ativas;
  var _busca = '';
  String? _escola;

  @override
  Widget build(BuildContext context) {
    final todas = ref.watch(matriculasProvider);
    final alunos = ref.watch(alunosRedeProvider);
    final escolas = ref.watch(escolasProvider);
    final turmas = ref.watch(turmasProvider);
    final daRede = ref.watch(escopoEscolaProvider) == null;
    final ano = ref.watch(hojeGestaoProvider).year;
    AlunoEscolar? alunoDe(Matricula m) => alunoPorId(alunos, m.alunoId);

    final doAno = todas.where((m) => m.anoLetivo == ano).toList();
    final ativas = doAno.where((m) => m.ativa).toList();
    final pendentes = ativas
        .where(
          (m) => m.faltando(comLaudo: alunoDe(m)?.temAee ?? false).isNotEmpty,
        )
        .length;
    int conta(bool Function(Matricula) f) => doAno.where(f).length;

    final b = _busca.toLowerCase();
    final lista = [
      for (final m in todas)
        if ((_escola == null || m.escolaId == _escola) &&
            _filtro.aceita(m, alunoDe(m)) &&
            (b.isEmpty ||
                m.numero.contains(b) ||
                (alunoDe(m)?.nome.toLowerCase().contains(b) ?? false)))
          m,
    ]..sort((x, y) => y.data.compareTo(x.data));

    final turmasVistas = [
      for (final t in turmas)
        if (_escola == null || t.escolaId == _escola) t,
    ];

    return PaginaGestao(
      titulo: 'Matrículas',
      subtitulo: daRede
          ? 'Ano letivo $ano · todas as unidades da rede'
          : 'Ano letivo $ano · ${escolas.firstOrNull?.nome ?? ''}',
      acoes: [
        BotaoCadastrar(
          rotulo: 'Nova matrícula',
          rota: _escola == null
              ? '/alunos/novo'
              : '/alunos/novo?escola=$_escola',
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/movimentacao'),
          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
          label: const Text('Movimentação'),
        ),
      ],
      children: [
        GradeGestao(
          larguraCard: 165,
          maxColunas: 5,
          children: [
            IndicadorGestao(
              rotulo: 'Ativas',
              valor: ativas.length.toDouble(),
              detalhe: 'alunos cadastrados no sistema',
              icone: Icons.how_to_reg_rounded,
              cor: CorGestao.success,
            ),
            IndicadorGestao(
              rotulo: 'Ingressos no ano',
              valor: conta(
                (m) =>
                    m.tipo == TipoMatricula.nova ||
                    m.tipo == TipoMatricula.transferenciaExterna,
              ).toDouble(),
              detalhe:
                  '${conta((m) => m.tipo == TipoMatricula.transferenciaRede)} '
                  'vindos de outra unidade',
              icone: Icons.login_rounded,
            ),
            IndicadorGestao(
              rotulo: 'Transferidos',
              valor: conta((m) => m.situacao == SituacaoMatricula.transferida)
                  .toDouble(),
              detalhe: 'saíram da unidade no ano',
              icone: Icons.logout_rounded,
              cor: CorGestao.ciano,
            ),
            IndicadorGestao(
              rotulo: 'Abandono',
              valor: conta(
                (m) =>
                    m.situacao == SituacaoMatricula.abandono ||
                    m.situacao == SituacaoMatricula.cancelada,
              ).toDouble(),
              detalhe: 'abandono ou cancelamento',
              icone: Icons.person_off_rounded,
              cor: CorGestao.danger,
            ),
            IndicadorGestao(
              rotulo: 'Documentos pendentes',
              valor: pendentes.toDouble(),
              detalhe: 'matrículas com documento faltando',
              icone: Icons.assignment_late_rounded,
              cor: CorGestao.warning,
              onTap: () => setState(() => _filtro = _Filtro.pendentes),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (turmasVistas.isNotEmpty)
          Entrada(
            indice: 1,
            child: CardGestao(
              titulo: 'Vagas por turma',
              subtitulo: 'Ocupação do Censo mais as matrículas do sistema',
              icone: Icons.event_seat_rounded,
              child: Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  for (final t in turmasVistas)
                    SizedBox(
                      width: 240,
                      child: _LinhaVagas(
                        turma: t,
                        ocupadas: ocupadasNaTurma(t, todas),
                        escola: daRede
                            ? escolaPorId(escolas, t.escolaId)?.nomeCurto
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Buscar por nome do aluno ou número da matrícula',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => setState(() => _busca = v.trim()),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final f in _Filtro.values)
              ChoiceChip(
                label: Text(f.rotulo),
                selected: _filtro == f,
                onSelected: (_) => setState(() => _filtro = f),
              ),
            if (daRede)
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String?>(
                  initialValue: _escola,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Unidade'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Todas as unidades'),
                    ),
                    for (final e in escolas)
                      DropdownMenuItem(
                        value: e.id,
                        child: Text(e.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma matrícula aqui',
            texto: 'Tente outro filtro ou outro nome.',
          )
        else
          GradeGestao(
            key: ValueKey('$_filtro|$_busca|$_escola'),
            larguraCard: 380,
            alturaCard: 176,
            children: [
              for (final m in lista)
                _CartaoMatricula(
                  matricula: m,
                  aluno: alunoDe(m),
                  turma: turmaPorId(turmas, m.turmaId),
                  escola: daRede
                      ? escolaPorId(escolas, m.escolaId)?.nome
                      : null,
                ),
            ],
          ),
      ],
    );
  }
}

class _LinhaVagas extends StatelessWidget {
  const _LinhaVagas({required this.turma, required this.ocupadas, this.escola});
  final TurmaEscolar turma;
  final int ocupadas;
  final String? escola;

  @override
  Widget build(BuildContext context) {
    final t = turma;
    final livres = t.capacidade - ocupadas;
    final cor = livres <= 0
        ? CorGestao.danger
        : livres <= 3
        ? CorGestao.warning
        : CorGestao.success;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${t.nome} · ${t.turno}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              livres <= 0 ? 'Lotada' : '$livres livres',
              style: TextStyle(fontWeight: FontWeight.w800, color: cor),
            ),
          ],
        ),
        if (escola != null)
          Text(
            escola!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: CorGestao.textSecondary,
            ),
          ),
        const SizedBox(height: 4),
        BarraProgresso(
          valor: t.capacidade == 0 ? 0 : (ocupadas / t.capacidade).clamp(0, 1),
          cor: cor,
          altura: 6,
        ),
        const SizedBox(height: 2),
        Text(
          '$ocupadas de ${t.capacidade} vagas',
          style: const TextStyle(fontSize: 11, color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

class _CartaoMatricula extends ConsumerWidget {
  const _CartaoMatricula({
    required this.matricula,
    required this.aluno,
    required this.turma,
    this.escola,
  });
  final Matricula matricula;
  final AlunoEscolar? aluno;
  final TurmaEscolar? turma;
  final String? escola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = matricula;
    final a = aluno;
    final text = Theme.of(context).textTheme;
    final faltando = m.ativa ? m.faltando(comLaudo: a?.temAee ?? false) : [];
    // a ficha só abre se o aluno ainda é da unidade de quem está vendo
    final visivel =
        a != null && alunoPorId(ref.watch(alunosProvider), a.id) != null;
    return CardGestao(
      onTap: visivel ? () => context.go('/alunos/${a.id}') : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarIniciais(
                a?.iniciais ?? '?',
                cor: corDaSituacao(m.situacao),
                raio: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a?.nome ?? 'Aluno ${m.alunoId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      [
                        'Nº ${m.numero}',
                        turma == null
                            ? 'sem turma'
                            : '${turma!.nome} · ${turma!.turno}',
                        ?escola,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: CorGestao.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _Acoes(matricula: m, aluno: a, visivel: visivel),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            m.ativa
                ? '${m.tipo.rotulo} em ${fmtData(m.data)}'
                      '${m.origem.isEmpty ? '' : ' · veio de ${m.origem}'}'
                : '${m.situacao.rotulo} em '
                      '${m.dataSaida == null ? '—' : fmtData(m.dataSaida!)}'
                      '${m.destino.isEmpty ? '' : ' para ${m.destino}'}'
                      '${m.motivoSaida.isEmpty ? '' : ' · ${m.motivoSaida}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
          ),
          const Spacer(),
          EtiquetasComVerMais(
            titulo: a?.nome ?? m.numero,
            etiquetas: [
              (m.situacao.rotulo, corDaSituacao(m.situacao)),
              if (m.ativa && m.turmaId.isEmpty)
                ('Sem turma', CorGestao.warning),
              for (final d in faltando)
                ('Falta: ${d.rotulo}', CorGestao.warning),
            ],
          ),
        ],
      ),
    );
  }
}

enum _Acao {
  ficha,
  documentos,
  turma,
  transferir,
  abandono,
  cancelar,
  declaracao,
}

class _Acoes extends ConsumerWidget {
  const _Acoes({
    required this.matricula,
    required this.aluno,
    required this.visivel,
  });
  final Matricula matricula;
  final AlunoEscolar? aluno;
  final bool visivel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = matricula;
    return PopupMenuButton<_Acao>(
      tooltip: 'Ações da matrícula',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (acao) => switch (acao) {
        _Acao.ficha => context.go('/alunos/${m.alunoId}'),
        _Acao.declaracao => context.go(
          '/relatorios/declaracao?aluno=${m.alunoId}',
        ),
        _Acao.documentos => _conferirDocumentos(context, ref, m, aluno),
        _Acao.turma => _trocarTurma(context, ref, m),
        _Acao.transferir => _transferir(context, ref, m, aluno),
        _Acao.abandono => _encerrar(
          context,
          ref,
          m,
          SituacaoMatricula.abandono,
        ),
        _Acao.cancelar => _encerrar(
          context,
          ref,
          m,
          SituacaoMatricula.cancelada,
        ),
      },
      itemBuilder: (_) => [
        if (visivel)
          const PopupMenuItem(
            value: _Acao.ficha,
            child: Text('Ficha do aluno'),
          ),
        if (m.ativa) ...[
          const PopupMenuItem(
            value: _Acao.documentos,
            child: Text('Conferir documentos'),
          ),
          const PopupMenuItem(
            value: _Acao.turma,
            child: Text('Trocar de turma'),
          ),
          const PopupMenuItem(
            value: _Acao.transferir,
            child: Text('Transferir'),
          ),
          const PopupMenuItem(
            value: _Acao.declaracao,
            child: Text('Declaração de matrícula'),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: _Acao.abandono,
            child: Text('Registrar abandono'),
          ),
          const PopupMenuItem(
            value: _Acao.cancelar,
            child: Text('Cancelar matrícula'),
          ),
        ],
      ],
    );
  }
}

void _avisar(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));

Future<void> _conferirDocumentos(
  BuildContext context,
  WidgetRef ref,
  Matricula m,
  AlunoEscolar? a,
) async {
  final marcados = {...m.documentos};
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Documentos da matrícula'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in DocumentoMatricula.values)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(d.rotulo),
                  value: marcados.contains(d),
                  onChanged: (v) => setState(
                    () => v == true ? marcados.add(d) : marcados.remove(d),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  ref.read(matriculasRedeProvider.notifier).conferirDocumentos(m.id, marcados);
  if (context.mounted) _avisar(context, 'Documentos atualizados');
}

Future<void> _trocarTurma(
  BuildContext context,
  WidgetRef ref,
  Matricula m,
) async {
  final matriculas = ref.read(matriculasRedeProvider);
  final turmas = [
    for (final t in ref.read(turmasRedeProvider))
      if (t.escolaId == m.escolaId && t.id != m.turmaId) t,
  ];
  if (turmas.isEmpty) {
    _avisar(context, 'A unidade não tem outra turma cadastrada');
    return;
  }
  String? escolhida;
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Trocar de turma'),
        content: SizedBox(
          width: 400,
          child: DropdownButtonFormField<String>(
            initialValue: escolhida,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Nova turma'),
            items: [
              for (final t in turmas)
                DropdownMenuItem(
                  value: t.id,
                  child: Text(
                    '${t.nome} · ${t.turno} · '
                    '${t.capacidade - ocupadasNaTurma(t, matriculas)} vagas',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => escolhida = v),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: escolhida == null
                ? null
                : () => Navigator.pop(context, true),
            child: const Text('Trocar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || escolhida == null) return;
  ref.read(matriculasRedeProvider.notifier).remanejar(m.id, escolhida!);
  if (context.mounted) _avisar(context, 'Aluno remanejado');
}

Future<void> _transferir(
  BuildContext context,
  WidgetRef ref,
  Matricula m,
  AlunoEscolar? a,
) async {
  // o destino pode ser qualquer unidade da rede, mesmo que o usuário só veja
  // a dele
  final escolas = [
    for (final e in ref.read(escolasRedeProvider))
      if (e.id != m.escolaId) e,
  ];
  final turmasRede = ref.read(turmasRedeProvider);
  String? destino;
  var turma = '';
  var externa = false;
  final escolaExterna = TextEditingController();
  final motivo = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) {
        final turmas = [
          for (final t in turmasRede)
            if (t.escolaId == destino) t,
        ];
        final pronto = externa
            ? escolaExterna.text.trim().isNotEmpty
            : destino != null;
        return AlertDialog(
          title: Text('Transferir ${a?.nome ?? 'aluno'}'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Na rede')),
                      ButtonSegment(value: true, label: Text('Fora da rede')),
                    ],
                    selected: {externa},
                    onSelectionChanged: (s) =>
                        setState(() => externa = s.first),
                  ),
                  const SizedBox(height: 14),
                  if (externa)
                    TextField(
                      controller: escolaExterna,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Escola de destino *',
                        hintText: 'Nome, rede e município',
                      ),
                    )
                  else ...[
                    DropdownButtonFormField<String>(
                      initialValue: destino,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Unidade de destino *',
                      ),
                      items: [
                        for (final e in escolas)
                          DropdownMenuItem(
                            value: e.id,
                            child: Text(
                              e.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        destino = v;
                        turma = '';
                      }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey(destino),
                      initialValue: turma,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Turma no destino',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('A unidade de destino enturma'),
                        ),
                        for (final t in turmas)
                          DropdownMenuItem(
                            value: t.id,
                            child: Text('${t.nome} · ${t.turno}'),
                          ),
                      ],
                      onChanged: (v) => setState(() => turma = v ?? ''),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: motivo,
                    decoration: const InputDecoration(
                      labelText: 'Motivo',
                      hintText: 'Ex.: mudança de endereço',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: pronto ? () => Navigator.pop(context, true) : null,
              child: const Text('Transferir'),
            ),
          ],
        );
      },
    ),
  );
  if (ok == true) {
    ref
        .read(matriculasRedeProvider.notifier)
        .transferir(
          id: m.id,
          escolaDestinoId: externa ? null : destino,
          turmaDestinoId: turma,
          destinoExterno: escolaExterna.text.trim(),
          motivo: motivo.text.trim(),
        );
    if (context.mounted) {
      _avisar(
        context,
        externa
            ? 'Transferência registrada. Emita a declaração de transferência.'
            : 'Transferido. A matrícula nova já aparece na unidade de destino.',
      );
    }
  }
  escolaExterna.dispose();
  motivo.dispose();
}

Future<void> _encerrar(
  BuildContext context,
  WidgetRef ref,
  Matricula m,
  SituacaoMatricula situacao,
) async {
  final motivo = TextEditingController();
  final abandono = situacao == SituacaoMatricula.abandono;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(abandono ? 'Registrar abandono' : 'Cancelar matrícula'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              abandono
                  ? 'Antes de registrar, confira se a busca ativa foi feita e '
                        'se o Conselho Tutelar foi avisado (ECA, art. 56).'
                  : 'Use só pra matrícula feita por engano ou desistência '
                        'antes do início das aulas.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: motivo,
              decoration: const InputDecoration(labelText: 'Motivo'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Voltar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: CorGestao.danger),
          onPressed: () => Navigator.pop(context, true),
          child: Text(abandono ? 'Registrar' : 'Cancelar matrícula'),
        ),
      ],
    ),
  );
  if (ok == true) {
    ref
        .read(matriculasRedeProvider.notifier)
        .encerrar(m.id, situacao, motivo.text.trim());
    if (context.mounted) _avisar(context, 'Matrícula encerrada');
  }
  motivo.dispose();
}
