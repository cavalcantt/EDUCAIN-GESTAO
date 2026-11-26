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
  todos('Todos'),
  risco('Busca ativa (< 75%)'),
  aee('Educação especial'),
  bolsa('Bolsa Família');

  const _Filtro(this.rotulo);
  final String rotulo;

  bool aceita(AlunoEscolar a) => switch (this) {
    todos => true,
    risco => a.situacao == SituacaoAluno.riscoEvasao,
    aee => a.temAee,
    bolsa => a.bolsaFamilia,
  };
}

/// Visão geral dos alunos, sala por sala: quem está em cada turma, a
/// frequência e quem pede atenção.
class AlunosScreen extends ConsumerStatefulWidget {
  const AlunosScreen({super.key});

  @override
  ConsumerState<AlunosScreen> createState() => _AlunosScreenState();
}

class _AlunosScreenState extends ConsumerState<AlunosScreen> {
  var _filtro = _Filtro.todos;
  var _busca = '';
  String? _escola;
  String? _turma;

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final turmas = ref.watch(turmasProvider);
    final matriculas = ref.watch(matriculasRedeProvider);
    final daRede = ref.watch(escopoEscolaProvider) == null;
    // quem saiu (transferido, abandono) fica só no histórico
    final ativos = [
      for (final a in ref.watch(alunosProvider))
        if (matriculaAtivaDe(matriculas, a.id) != null &&
            (_escola == null || a.escolaId == _escola))
          a,
    ];
    final b = _busca.toLowerCase();
    final lista = [
      for (final a in ativos)
        if ((_turma == null || a.turmaId == _turma) &&
            _filtro.aceita(a) &&
            (b.isEmpty ||
                a.nome.toLowerCase().contains(b) ||
                a.matricula.contains(b)))
          a,
    ]..sort((x, y) => x.nome.compareTo(y.nome));

    final turmasDoFiltro = [
      for (final t in turmas)
        if (_escola == null || t.escolaId == _escola) t,
    ];
    // uma turma por cartão, na ordem das unidades; sem turma no fim
    final grupos = <(TurmaEscolar?, List<AlunoEscolar>)>[
      for (final t in turmasDoFiltro)
        if (lista.any((a) => a.turmaId == t.id))
          (
            t,
            [
              for (final a in lista)
                if (a.turmaId == t.id) a,
            ],
          ),
      if (lista.any((a) => turmaPorId(turmas, a.turmaId) == null))
        (
          null,
          [
            for (final a in lista)
              if (turmaPorId(turmas, a.turmaId) == null) a,
          ],
        ),
    ];
    final frequencia = ativos.isEmpty
        ? 0.0
        : ativos.fold(0.0, (s, a) => s + a.frequenciaPercent) / ativos.length;

    return PaginaGestao(
      titulo: 'Alunos',
      subtitulo: daRede
          ? 'Visão geral por turma · todas as unidades'
          : 'Visão geral por turma · ${escolas.firstOrNull?.nome ?? ''}',
      acoes: [
        BotaoCadastrar(
          rotulo: 'Matricular aluno',
          rota: _escola == null
              ? '/alunos/novo'
              : '/alunos/novo?escola=$_escola',
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/busca_ativa'),
          icon: const Icon(Icons.person_search_rounded, size: 18),
          label: const Text('Relatório de busca ativa'),
        ),
      ],
      children: [
        GradeGestao(
          larguraCard: 165,
          maxColunas: 5,
          children: [
            IndicadorGestao(
              rotulo: 'Alunos ativos',
              valor: ativos.length.toDouble(),
              detalhe: 'com cadastro no sistema',
              icone: Icons.groups_rounded,
            ),
            IndicadorGestao(
              rotulo: 'Frequência média',
              valor: frequencia,
              formato: (v) => fmtPct(v),
              detalhe: 'mínimo de 75% (LDB)',
              icone: Icons.event_available_rounded,
              cor: CorGestao.frequencia(frequencia),
              corValor: CorGestao.frequencia(frequencia),
            ),
            IndicadorGestao(
              rotulo: 'Busca ativa',
              valor: ativos
                  .where((a) => a.situacao == SituacaoAluno.riscoEvasao)
                  .length
                  .toDouble(),
              detalhe: 'frequência abaixo de 75%',
              icone: Icons.person_search_rounded,
              cor: CorGestao.danger,
              onTap: () => setState(() => _filtro = _Filtro.risco),
            ),
            IndicadorGestao(
              rotulo: 'Educação especial',
              valor: ativos.where((a) => a.temAee).length.toDouble(),
              detalhe: 'público do AEE',
              icone: Icons.accessibility_new_rounded,
              cor: CorGestao.roxo,
              onTap: () => setState(() => _filtro = _Filtro.aee),
            ),
            IndicadorGestao(
              rotulo: 'Sem turma',
              valor: ativos
                  .where((a) => turmaPorId(turmas, a.turmaId) == null)
                  .length
                  .toDouble(),
              detalhe: 'aguardando enturmação',
              icone: Icons.class_outlined,
              cor: CorGestao.warning,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 360,
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Buscar por nome ou matrícula',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _busca = v.trim()),
              ),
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
                  onChanged: (v) => setState(() {
                    _escola = v;
                    _turma = null;
                  }),
                ),
              ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String?>(
                key: ValueKey(_escola),
                initialValue: _turma,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Turma'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Todas as turmas'),
                  ),
                  for (final t in turmasDoFiltro)
                    DropdownMenuItem(
                      value: t.id,
                      child: Text(
                        daRede && _escola == null
                            ? '${t.nome} · ${escolaPorId(escolas, t.escolaId)?.nomeCurto ?? ''}'
                            : '${t.nome} · ${t.turno}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _turma = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in _Filtro.values)
              ChoiceChip(
                label: Text(f.rotulo),
                selected: _filtro == f,
                onSelected: (_) => setState(() => _filtro = f),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (grupos.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum aluno encontrado',
            texto: 'Tente outro nome, turma ou filtro.',
          )
        else
          for (final (i, (turma, alunos)) in grupos.indexed) ...[
            Entrada(
              indice: i,
              child: _CartaoTurma(
                turma: turma,
                alunos: alunos,
                ocupadas: turma == null
                    ? null
                    : ocupadasNaTurma(turma, matriculas),
                escola: daRede && turma != null
                    ? escolaPorId(escolas, turma.escolaId)?.nomeCurto
                    : null,
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

Color corDoAluno(AlunoEscolar a) => switch (a.situacao) {
  SituacaoAluno.riscoEvasao => CorGestao.danger,
  SituacaoAluno.aee => CorGestao.roxo,
  SituacaoAluno.regular => CorGestao.primary,
};

/// Uma sala de aula: a turma e os alunos dela.
class _CartaoTurma extends StatelessWidget {
  const _CartaoTurma({
    required this.turma,
    required this.alunos,
    this.ocupadas,
    this.escola,
  });
  final TurmaEscolar? turma;
  final List<AlunoEscolar> alunos;
  final int? ocupadas;
  final String? escola;

  @override
  Widget build(BuildContext context) {
    final t = turma;
    return CardGestao(
      titulo: t == null ? 'Sem turma' : '${t.nome} · ${t.turno}',
      subtitulo: t == null
          ? 'Matriculados aguardando enturmação'
          : [
              ?escola,
              t.etapa.curto,
              'Regente: ${t.professorRegente}',
              '$ocupadas de ${t.capacidade} vagas',
              'freq. ${fmtPct(t.frequenciaMedia)}',
            ].join(' · '),
      icone: t == null ? Icons.class_outlined : Icons.class_rounded,
      corIcone: t == null ? CorGestao.warning : CorGestao.primary,
      acao: t == null
          ? TextButton(
              onPressed: () => context.go('/matriculas'),
              child: const Text('Enturmar'),
            )
          : TextButton(
              onPressed: () =>
                  context.go('/relatorios/boletim?escola=${t.escolaId}'),
              child: const Text('Mapa de notas'),
            ),
      // sala cheia: os 6 primeiros e "ver mais"
      child: ListaComVerMais(
        limite: 6,
        separador: const Divider(height: 1),
        children: [for (final a in alunos) _LinhaAluno(aluno: a)],
      ),
    );
  }
}

class _LinhaAluno extends StatelessWidget {
  const _LinhaAluno({required this.aluno});
  final AlunoEscolar aluno;

  @override
  Widget build(BuildContext context) {
    final a = aluno;
    final corFreq = CorGestao.frequencia(a.frequenciaPercent);
    final largo = ehLargo(context);
    final etiquetas = [
      if (a.situacao == SituacaoAluno.riscoEvasao)
        EtiquetaGestao(
          '${a.faltasConsecutivas} faltas seguidas',
          cor: CorGestao.danger,
        ),
      if (a.temAee) const EtiquetaGestao('AEE', cor: CorGestao.roxo),
      if (a.bolsaFamilia)
        const EtiquetaGestao('Bolsa Família', cor: CorGestao.laranja),
      if (a.mediaGeral != null)
        EtiquetaGestao(
          'Média ${fmtDec(a.mediaGeral!)}',
          cor: CorGestao.nota(a.mediaGeral!),
        ),
    ];
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.go('/alunos/${a.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            AvatarIniciais(a.iniciais, cor: corDoAluno(a), raio: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Matrícula ${a.matricula}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                  if (!largo && etiquetas.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: etiquetas),
                  ],
                ],
              ),
            ),
            if (largo) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  runSpacing: 6,
                  children: etiquetas,
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 140,
                child: BarraProgresso(
                  valor: a.frequenciaPercent / 100,
                  cor: corFreq,
                  altura: 7,
                  marca: .75,
                ),
              ),
            ],
            const SizedBox(width: 10),
            SizedBox(
              width: 52,
              child: Text(
                fmtPct(a.frequenciaPercent),
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: FontWeight.w900, color: corFreq),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: CorGestao.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
