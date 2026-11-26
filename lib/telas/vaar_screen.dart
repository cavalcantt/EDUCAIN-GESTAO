import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/vaar_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;

const coresRaca = {
  'Branca': CorGestao.primary,
  'Preta': CorGestao.roxo,
  'Parda': CorGestao.laranja,
  'Amarela': CorGestao.accent,
  'Indígena': CorGestao.success,
  'Não declarada': CorGestao.textSecondary,
};

Color corResultado(ResultadoVaar r) => switch (r) {
  ResultadoVaar.promovido => CorGestao.success,
  ResultadoVaar.promovidoConselho => CorGestao.primary,
  ResultadoVaar.continuidade => CorGestao.ciano,
  ResultadoVaar.progressao => CorGestao.roxo,
  ResultadoVaar.retidoFrequencia => CorGestao.warning,
  ResultadoVaar.retidoRendimento => CorGestao.danger,
};

class VaarScreen extends ConsumerStatefulWidget {
  const VaarScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<VaarScreen> createState() => _VaarScreenState();
}

class _VaarScreenState extends ConsumerState<VaarScreen> {
  String? _escola;
  late final int _ano = ref.read(hojeGestaoProvider).year;

  static const abas = [
    ('painel', 'Rendimento por raça/cor', Icons.bar_chart_rounded),
    ('aprendizagem', 'Equidade na aprendizagem', Icons.balance_rounded),
    (
      'acompanhamento',
      'Frequência e médias baixas',
      Icons.warning_amber_rounded,
    ),
    ('regras', 'Regras', Icons.tune_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasProvider);
    final todas = ref.watch(linhasVaarProvider);
    final linhas = [
      for (final l in todas)
        if (_escola == null || l.escolaId == _escola) l,
    ];
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'VAAR — equidade',
      subtitulo: 'Rendimento final e aprendizagem por raça/cor (condicionalidades do VAAR, Lei 14.113/2020)',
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
                    onSelected: (_) => context.replace('/vaar?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 140,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _ano,
                decoration: const InputDecoration(labelText: 'Ano letivo'),
                items: [DropdownMenuItem(value: _ano, child: Text('$_ano'))],
                onChanged: (_) {},
              ),
            ),
            if (u.daRede)
              SizedBox(
                width: 300,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _escola,
                  decoration: const InputDecoration(labelText: 'Unidade'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Toda a rede (SME)'),
                    ),
                    for (final x in escolas)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(x.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (linhas.isEmpty && abas[atual].$1 != 'regras')
          const VazioGestao(
            titulo: 'Sem alunos do ensino fundamental com notas nesta seleção',
            icone: Icons.bar_chart_rounded,
          )
        else
          switch (abas[atual].$1) {
            'aprendizagem' => _Aprendizagem(linhas: linhas),
            'acompanhamento' => _Acompanhamento(linhas: linhas),
            'regras' => const _Regras(),
            _ => _Painel(
              linhas: linhas,
              escola: _escola == null
                  ? 'Rede municipal'
                  : escolaPorId(escolas, _escola!)?.nome ?? '',
            ),
          },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── painel (1488 a 1490, 1492, 1493) ─────────────────────────────────────

class _Painel extends StatelessWidget {
  const _Painel({required this.linhas, required this.escola});
  final List<LinhaVaar> linhas;
  final String escola;

  @override
  Widget build(BuildContext context) {
    int n(ResultadoVaar r, [String? g]) => linhas
        .where((l) => l.resultado == r && (g == null || l.grupo == g))
        .length;
    int total(String g) => linhas.where((l) => l.grupo == g).length;
    final grupos = [
      for (final g in gruposRaca)
        if (total(g) > 0) g,
    ];
    final tabela = [
      for (final g in grupos)
        [
          g,
          '${total(g)}',
          for (final r in ResultadoVaar.values)
            '${n(r, g)} (${fmtPct(total(g) == 0 ? 0 : n(r, g) / total(g) * 100, 0)})',
        ],
      [
        'Total',
        '${linhas.length}',
        for (final r in ResultadoVaar.values)
          '${n(r)} (${fmtPct(n(r) / linhas.length * 100, 0)})',
      ],
    ];
    final cols = [
      'Raça/cor',
      'Alunos',
      for (final r in ResultadoVaar.values) r.rotulo,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradeGestao(
          larguraCard: 160,
          maxColunas: 6,
          children: [
            for (final r in ResultadoVaar.values)
              IndicadorGestao(
                rotulo: r.rotulo,
                valor: n(r).toDouble(),
                detalhe: fmtPct(n(r) / linhas.length * 100, 1),
                icone: Icons.people_alt_rounded,
                cor: corResultado(r),
              ),
          ],
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Distribuição de rendimento final por raça/cor',
          subtitulo:
              '$escola · ${linhas.length} alunos · toque numa barra para ver os números',
          icone: Icons.stacked_bar_chart_rounded,
          acao: Wrap(
            children: [
              TextButton(
                onPressed: () => exportarTabela(
                  'Rendimento final por raça-cor — $escola',
                  cols,
                  tabela,
                  excel: false,
                  unidade: 'VAAR',
                ),
                child: const Text('PDF'),
              ),
              TextButton(
                onPressed: () => exportarTabela(
                  'Rendimento final por raça-cor — $escola',
                  cols,
                  tabela,
                  excel: true,
                  unidade: 'VAAR',
                ),
                child: const Text('Excel'),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final g in grupos) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                    '$g · ${total(g)} alunos',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: coresRaca[g],
                    ),
                  ),
                ),
                _BarraEmpilhada(
                  partes: [for (final r in ResultadoVaar.values) (r, n(r, g))],
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  for (final r in ResultadoVaar.values)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          color: corResultado(r),
                        ),
                        const SizedBox(width: 4),
                        Text(r.rotulo, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Taxa de aprovação por raça/cor',
          subtitulo: 'Promovidos, pelo conselho, em continuidade e em progressão sobre o total do grupo',
          icone: Icons.trending_up_rounded,
          child: BarrasHorizontais(
            maximo: 100,
            itens: [
              for (final g in grupos)
                () {
                  final ap = linhas
                      .where(
                        (l) =>
                            l.grupo == g &&
                            l.resultado != ResultadoVaar.retidoFrequencia &&
                            l.resultado != ResultadoVaar.retidoRendimento,
                      )
                      .length;
                  return ItemBarra(
                    g,
                    ap / total(g) * 100,
                    texto: fmtPct(ap / total(g) * 100, 0),
                    cor: coresRaca[g]!,
                  );
                }(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [for (final c in cols) DataColumn(label: Text(c))],
              rows: [
                for (final l in tabela)
                  DataRow(cells: [for (final v in l) DataCell(Text(v))]),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Barra 100% com as categorias do grupo; tocar mostra os números (1489).
class _BarraEmpilhada extends StatelessWidget {
  const _BarraEmpilhada({required this.partes});
  final List<(ResultadoVaar, int)> partes;

  @override
  Widget build(BuildContext context) {
    final total = partes.fold(0, (a, p) => a + p.$2);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Row(
        children: [
          for (final (r, v) in partes)
            if (v > 0)
              Expanded(
                flex: v,
                child: Tooltip(
                  message: '${r.rotulo}: $v (${fmtPct(v / total * 100, 1)})',
                  triggerMode: TooltipTriggerMode.tap,
                  child: Container(
                    height: 26,
                    color: corResultado(r),
                    alignment: Alignment.center,
                    child: Text(
                      v / total >= .12 ? fmtPct(v / total * 100, 0) : '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ── equidade na aprendizagem (1494) ──────────────────────────────────────

class _Aprendizagem extends StatelessWidget {
  const _Aprendizagem({required this.linhas});
  final List<LinhaVaar> linhas;

  @override
  Widget build(BuildContext context) {
    double? media(String disc, [String? g]) {
      final ns = [
        for (final l in linhas)
          if ((g == null || l.grupo == g) &&
              l.aluno.notasPorDisciplina[disc] != null)
            l.aluno.notasPorDisciplina[disc]!,
      ];
      return ns.isEmpty ? null : ns.reduce((a, b) => a + b) / ns.length;
    }

    final grupos = [
      for (final g in gruposRaca)
        if (linhas.any((l) => l.grupo == g)) g,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final disc in ['Língua Portuguesa', 'Matemática']) ...[
          CardGestao(
            titulo: disc,
            subtitulo:
                'Média da rede ${media(disc) == null ? '—' : fmtDec(media(disc)!)} · diferença de cada grupo para a média',
            icone: disc == 'Matemática'
                ? Icons.calculate_rounded
                : Icons.menu_book_rounded,
            child: BarrasHorizontais(
              maximo: 10,
              itens: [
                for (final g in grupos)
                  if (media(disc, g) != null)
                    ItemBarra(
                      '$g (${linhas.where((l) => l.grupo == g).length})',
                      media(disc, g)!,
                      texto:
                          '${fmtDec(media(disc, g)!)} (${media(disc, g)! - media(disc)! >= 0 ? '+' : ''}${fmtDec(media(disc, g)! - media(disc)!)})',
                      cor: coresRaca[g]!,
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const Text(
          'Grupos com poucos alunos oscilam muito: leia a diferença junto com a quantidade entre parênteses.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

// ── acompanhamento integrado ao diário (1491) ────────────────────────────

class _Acompanhamento extends ConsumerWidget {
  const _Acompanhamento({required this.linhas});
  final List<LinhaVaar> linhas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(vaarProvider).config;
    final risco =
        [
          for (final l in linhas)
            if (l.aluno.frequenciaPercent < c.frequenciaMinima ||
                (l.aluno.mediaGeral ?? 10) < c.mediaMinima)
              l,
        ]..sort(
          (a, b) =>
              a.aluno.frequenciaPercent.compareTo(b.aluno.frequenciaPercent),
        );
    final turmas = {for (final t in ref.watch(turmasRedeProvider)) t.id: t};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${risco.length} aluno(s) com frequência abaixo de ${fmtDec(c.frequenciaMinima, 0)}% ou média abaixo de ${fmtDec(c.mediaMinima, 0)} — dados do diário de classe e do rendimento bimestral.',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 8),
        for (final l in risco)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AvatarIniciais(l.aluno.nome),
            title: Text(l.aluno.nome),
            subtitle: Text(
              '${turmas[l.aluno.turmaId]?.nome ?? ''} · ${l.grupo} · frequência ${fmtPct(l.aluno.frequenciaPercent, 1)} · média ${l.aluno.mediaGeral == null ? '—' : fmtDec(l.aluno.mediaGeral!)}',
            ),
            trailing: Wrap(
              children: [
                EtiquetaGestao(
                  l.resultado.rotulo,
                  cor: corResultado(l.resultado),
                ),
                IconButton(
                  tooltip: 'Diário da turma',
                  onPressed: () => context.go('/diario/${l.aluno.turmaId}'),
                  icon: const Icon(Icons.menu_book_outlined),
                ),
              ],
            ),
            onTap: () => context.go('/alunos/${l.aluno.id}'),
          ),
      ],
    );
  }
}

class _Regras extends ConsumerWidget {
  const _Regras();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(vaarProvider);
    final n = ref.read(vaarProvider.notifier);
    final linhas = ref.watch(linhasVaarProvider);
    final abaixo = [
      for (final l in linhas)
        if (l.aluno.frequenciaPercent >= e.config.frequenciaMinima &&
            (l.aluno.mediaGeral ?? 10) < e.config.mediaMinima)
          l,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Como cada aluno é classificado',
          icone: Icons.rule_rounded,
          child: Text(
            '• Frequência abaixo de ${fmtDec(e.config.frequenciaMinima, 0)}%: retido por frequência (LDB, art. 24, VI).\n'
            '• ${e.config.seriesContinuidade.join(' e ')}: em continuidade — os três anos iniciais são ciclo sem interrupção (Resolução CNE/CEB nº 7/2010, art. 30).\n'
            '• Séries em progressão continuada: escolha da rede (abaixo).\n'
            '• Média abaixo de ${fmtDec(e.config.mediaMinima, 0)}: retido por rendimento, salvo deliberação do conselho de classe.\n'
            '• Os demais: promovidos.',
          ),
        ),
        TituloSecao('Séries em progressão continuada'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in [
              '3º ano',
              '4º ano',
              '5º ano',
              '6º ano',
              '7º ano',
              '8º ano',
              '9º ano',
            ])
              FilterChip(
                label: Text(s),
                selected: e.config.seriesProgressao.contains(s),
                onSelected: (v) => n.progressao(s, v),
              ),
          ],
        ),
        TituloSecao('Deliberação do conselho de classe'),
        if (abaixo.isEmpty)
          const Text('Nenhum aluno com média abaixo da mínima.'),
        for (final l in abaixo)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.aluno.nome),
            subtitle: Text('Média ${fmtDec(l.aluno.mediaGeral!)} · ${l.serie}'),
            value: e.conselho.contains(l.aluno.id),
            onChanged: (v) => n.conselho(l.aluno.id, v ?? false),
          ),
      ],
    );
  }
}
