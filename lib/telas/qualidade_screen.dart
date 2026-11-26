import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/qualidade_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _h(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Color corFatura(double pct) => pct >= 100
    ? CorGestao.success
    : pct >= 90
    ? CorGestao.primary
    : pct >= 80
    ? CorGestao.warning
    : CorGestao.danger;

/// Situação da escola no período, para listas e filtros.
enum SituacaoEscola {
  respondida('Respondida', CorGestao.success),
  rascunho('Em rascunho', CorGestao.warning),
  pendente('Pendente', CorGestao.danger);

  const SituacaoEscola(this.rotulo, this.cor);
  final String rotulo;
  final Color cor;
}

SituacaoEscola situacaoEscola(
  EstadoQualidade e,
  String periodoId,
  String escolaId,
) {
  final a = e.avaliacao(periodoId, escolaId);
  return a == null
      ? SituacaoEscola.pendente
      : a.finalizada
      ? SituacaoEscola.respondida
      : SituacaoEscola.rascunho;
}

/// Escolas liberadas do DME — as únicas que entram nas consultas (1242, 1244).
List<EscolaMunicipal> escolasLiberadas(
  EstadoQualidade e,
  List<EscolaMunicipal> todas,
) => [
  for (final x in todas)
    if (e.liberada(x.id) &&
        (e.liberacoes[x.id]?.dme ?? dmeGuararapes) == dmeGuararapes)
      x,
];

class QualidadeScreen extends ConsumerWidget {
  const QualidadeScreen({super.key, this.aba});
  final String? aba;

  static const abasSme = [
    ('painel', 'Painel', Icons.space_dashboard_outlined),
    ('periodos', 'Períodos', Icons.event_note_outlined),
    ('unidades', 'Unidades', Icons.school_outlined),
    ('relatorios', 'Relatórios', Icons.summarize_outlined),
    ('historico', 'Histórico', Icons.history_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    if (!u.daRede) return const _AreaEscola();
    final atual = abasSme
        .indexWhere((x) => x.$1 == aba)
        .clamp(0, abasSme.length - 1);
    return PaginaGestao(
      titulo: 'Qualidade dos serviços',
      subtitulo:
          'Avaliação mensal da limpeza e conservação terceirizadas · ${nomesDme[dmeGuararapes]}',
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, x) in abasSme.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(x.$3, size: 18),
                    label: Text(x.$2),
                    selected: i == atual,
                    onSelected: (_) =>
                        context.replace('/qualidade?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (abasSme[atual].$1) {
          'periodos' => const _Periodos(),
          'unidades' => const _Unidades(),
          'relatorios' => const _Relatorios(),
          'historico' => const _Historico(),
          _ => const _Painel(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Escolha do período nas abas da SME (o mais recente por padrão).
class _SeletorPeriodo extends ConsumerWidget {
  const _SeletorPeriodo({required this.valor, required this.aoMudar});
  final String? valor;
  final ValueChanged<String> aoMudar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ps = [...ref.watch(qualidadeProvider).periodos]
      ..sort((a, b) => (b.ano * 12 + b.mes).compareTo(a.ano * 12 + a.mes));
    return SizedBox(
      width: 260,
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: valor ?? ps.firstOrNull?.id,
        decoration: const InputDecoration(labelText: 'Período'),
        items: [
          for (final p in ps)
            DropdownMenuItem(
              value: p.id,
              child: Text('${p.rotulo} · ${p.aberto ? 'aberto' : 'fechado'}'),
            ),
        ],
        onChanged: (v) => v == null ? null : aoMudar(v),
      ),
    );
  }
}

String? _ultimoPeriodo(EstadoQualidade e) =>
    ([...e.periodos]
          ..sort((a, b) => (b.ano * 12 + b.mes).compareTo(a.ano * 12 + a.mes)))
        .firstOrNull
        ?.id;

// ── painel (1225, 1293 a 1298) ───────────────────────────────────────────

class _Painel extends ConsumerStatefulWidget {
  const _Painel();

  @override
  ConsumerState<_Painel> createState() => _PainelState();
}

class _PainelState extends ConsumerState<_Painel> {
  String? _periodo;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(qualidadeProvider);
    final escolas = escolasLiberadas(e, ref.watch(escolasRedeProvider));
    final pid = _periodo ?? _ultimoPeriodo(e);
    if (pid == null) {
      return const VazioGestao(
        titulo: 'Nenhum período criado',
        icone: Icons.event_note_outlined,
      );
    }
    final p = e.periodo(pid)!;
    final fin = [
      for (final x in escolas)
        if (e.avaliacao(pid, x.id)?.finalizada ?? false)
          e.avaliacao(pid, x.id)!,
    ];
    final pendentes = [
      for (final x in escolas)
        if (situacaoEscola(e, pid, x.id) != SituacaoEscola.respondida) x,
    ];
    final media = fin.isEmpty
        ? 0.0
        : fin.fold(0.0, (s, a) => s + a.nota) / fin.length;
    final fatura = fin.isEmpty
        ? 0.0
        : fin.fold(0.0, (s, a) => s + a.percentualFatura) / fin.length;
    final ranking = [...fin]..sort((a, b) => b.nota.compareTo(a.nota));
    String nome(String id) => escolaPorId(escolas, id)?.nome ?? id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: _SeletorPeriodo(
            valor: pid,
            aoMudar: (v) => setState(() => _periodo = v),
          ),
        ),
        const SizedBox(height: 12),
        GradeGestao(
          larguraCard: 165,
          maxColunas: 5,
          children: [
            IndicadorGestao(
              rotulo: 'Unidades liberadas',
              valor: escolas.length.toDouble(),
              icone: Icons.school_rounded,
              detalhe: p.aberto
                  ? 'período aberto até ${fmtData(p.dataLimite)}'
                  : 'período fechado',
            ),
            IndicadorGestao(
              rotulo: 'Respondidas',
              valor: fin.length.toDouble(),
              icone: Icons.task_alt_rounded,
              cor: CorGestao.success,
            ),
            IndicadorGestao(
              rotulo: 'Pendentes',
              valor: pendentes.length.toDouble(),
              icone: Icons.pending_actions_rounded,
              cor: CorGestao.danger,
            ),
            IndicadorGestao(
              rotulo: 'Média geral',
              valor: media,
              formato: (v) => fmtDec(v),
              icone: Icons.grade_rounded,
              cor: CorGestao.roxo,
              detalhe: 'nota de 30 a 100',
            ),
            IndicadorGestao(
              rotulo: 'Fatura média liberada',
              valor: fatura,
              formato: (v) => fmtPct(v, 0),
              icone: Icons.receipt_long_rounded,
              cor: corFatura(fatura),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, c) {
            final largo = c.maxWidth >= 900;
            final faixas = CardGestao(
              titulo: 'Distribuição por faixa de fatura',
              subtitulo: 'Percentual gravado em cada avaliação finalizada',
              icone: Icons.stacked_bar_chart_rounded,
              child: BarrasHorizontais(
                maximo: escolas.isEmpty ? 1 : escolas.length.toDouble(),
                itens: [
                  for (final f in faixasFatura)
                    ItemBarra(
                      rotuloFaixa(f.$2),
                      fin
                          .where((a) => a.percentualFatura == f.$2)
                          .length
                          .toDouble(),
                      texto:
                          '${fin.where((a) => a.percentualFatura == f.$2).length}',
                      cor: corFatura(f.$2),
                    ),
                ],
              ),
            );
            final rank = CardGestao(
              titulo: 'Ranking por nota',
              icone: Icons.leaderboard_rounded,
              child: Column(
                children: [
                  if (ranking.isEmpty)
                    const Text('Nenhuma avaliação finalizada'),
                  for (final (i, a) in ranking.take(8).indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Text(
                        '${i + 1}º',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      title: Text(
                        nome(a.escolaId),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: EtiquetaGestao(
                        '${fmtDec(a.nota)} · ${fmtPct(a.percentualFatura, 0)}',
                        cor: corFatura(a.percentualFatura),
                      ),
                      onTap: () => detalheAvaliacao(context, ref, a),
                    ),
                ],
              ),
            );
            return largo
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: faixas),
                      const SizedBox(width: 12),
                      Expanded(child: rank),
                    ],
                  )
                : Column(children: [faixas, const SizedBox(height: 12), rank]);
          },
        ),
        TituloSecao('Pendências (${pendentes.length})'),
        if (pendentes.isEmpty)
          const Text('Todas as unidades liberadas responderam.'),
        for (final x in pendentes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.circle,
              size: 12,
              color: situacaoEscola(e, pid, x.id).cor,
            ),
            title: Text(x.nome),
            subtitle: Text(
              '${situacaoEscola(e, pid, x.id).rotulo} · ${() {
                final s = e.situacao(p, x.id);
                return '${s.aberto ? 'aberto' : 'fechado'} até ${fmtData(s.limite)}${s.individual ? ' (regra individual)' : ''}';
              }()}',
            ),
          ),
        TituloSecao('Resumo dos períodos'),
        for (final q in [
          ...e.periodos,
        ]..sort((a, b) => (b.ano * 12 + b.mes).compareTo(a.ano * 12 + a.mes)))
          () {
            final f = [
              for (final x in escolas)
                if (e.avaliacao(q.id, x.id)?.finalizada ?? false)
                  e.avaliacao(q.id, x.id)!,
            ];
            final m = f.isEmpty
                ? 0.0
                : f.fold(0.0, (s, a) => s + a.nota) / f.length;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(q.rotulo),
              subtitle: Text(
                '${q.aberto ? 'Aberto' : 'Fechado'} · limite ${fmtData(q.dataLimite)} · ${f.length} de ${escolas.length} respondidas',
              ),
              trailing: Text(
                f.isEmpty ? '—' : 'média ${fmtDec(m)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            );
          }(),
      ],
    );
  }
}

// ── períodos (1228 a 1238, 1247 a 1255) ──────────────────────────────────

class _Periodos extends ConsumerStatefulWidget {
  const _Periodos();

  @override
  ConsumerState<_Periodos> createState() => _PeriodosState();
}

class _PeriodosState extends ConsumerState<_Periodos> {
  final _marcados = <String>{};
  String? _aberto;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(qualidadeProvider);
    final n = ref.read(qualidadeProvider.notifier);
    final ps = [...e.periodos]
      ..sort((a, b) => (b.ano * 12 + b.mes).compareTo(a.ano * 12 + a.mes));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _novo(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo período'),
            ),
            if (_marcados.isNotEmpty) ...[
              OutlinedButton(
                onPressed: () {
                  final q = n.emLote(_marcados, true);
                  setState(_marcados.clear);
                  _avisar(context, '$q período(s) aberto(s)');
                },
                child: Text('Abrir ${_marcados.length} selecionado(s)'),
              ),
              OutlinedButton(
                onPressed: () {
                  final q = n.emLote(_marcados, false);
                  setState(_marcados.clear);
                  _avisar(context, '$q período(s) fechado(s)');
                },
                child: Text('Fechar ${_marcados.length} selecionado(s)'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        for (final p in ps)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Checkbox(
                        value: _marcados.contains(p.id),
                        onChanged: (v) => setState(
                          () =>
                              v! ? _marcados.add(p.id) : _marcados.remove(p.id),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.rotulo,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Limite ${fmtData(p.dataLimite)} · ${p.regras.length} regra(s) individual(is)',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: CorGestao.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: p.aberto,
                        onChanged: (v) => n.abrirFechar(p.id, v),
                      ),
                      Text(p.aberto ? 'Aberto' : 'Fechado'),
                    ],
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: p.dataLimite,
                            firstDate: DateTime(p.ano, p.mes),
                            lastDate: DateTime(p.ano + 1, 12, 31),
                            helpText: 'Data limite global',
                          );
                          if (d != null) n.editarLimite(p.id, d);
                        },
                        icon: const Icon(
                          Icons.edit_calendar_outlined,
                          size: 18,
                        ),
                        label: const Text('Data limite'),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(
                          () => _aberto = _aberto == p.id ? null : p.id,
                        ),
                        icon: Icon(
                          _aberto == p.id
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                        ),
                        label: const Text('Escolas'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            context.replace('/qualidade?aba=historico'),
                        icon: const Icon(Icons.history_rounded, size: 18),
                        label: const Text('Histórico'),
                      ),
                    ],
                  ),
                  if (_aberto == p.id) _EscolasDoPeriodo(periodoId: p.id),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _novo(BuildContext context) async {
    final hoje = ref.read(hojeGestaoProvider);
    var ano = hoje.year, mes = hoje.month;
    var limite = DateTime(hoje.year, hoje.month + 1, 10);
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Novo período de avaliação'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: dmeGuararapes,
                  decoration: const InputDecoration(
                    labelText: 'Secretaria / Departamento',
                  ),
                  items: [
                    for (final d in nomesDme.entries)
                      DropdownMenuItem(
                        value: d.key,
                        child: Text(d.value, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (_) {},
                ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: mes,
                        decoration: const InputDecoration(labelText: 'Mês'),
                        items: [
                          for (var m = 1; m <= 12; m++)
                            DropdownMenuItem(value: m, child: Text('$m')),
                        ],
                        onChanged: (v) => set(() => mes = v ?? mes),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: ano,
                        decoration: const InputDecoration(labelText: 'Ano'),
                        items: [
                          for (var a = hoje.year - 1; a <= hoje.year + 1; a++)
                            DropdownMenuItem(value: a, child: Text('$a')),
                        ],
                        onChanged: (v) => set(() => ano = v ?? ano),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: limite,
                      firstDate: DateTime(hoje.year - 1),
                      lastDate: DateTime(hoje.year + 2),
                    );
                    if (d != null) set(() => limite = d);
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text('Data limite: ${fmtData(limite)}'),
                ),
                if (erro != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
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
                final r = ref
                    .read(qualidadeProvider.notifier)
                    .criarPeriodo(ano, mes, limite);
                if (r == null) {
                  Navigator.pop(ctx);
                  _avisar(context, 'Período criado e aberto');
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EscolasDoPeriodo extends ConsumerWidget {
  const _EscolasDoPeriodo({required this.periodoId});
  final String periodoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(qualidadeProvider);
    final n = ref.read(qualidadeProvider.notifier);
    final p = e.periodo(periodoId)!;
    final escolas = escolasLiberadas(e, ref.watch(escolasRedeProvider));
    return Column(
      children: [
        const Divider(),
        for (final x in escolas)
          () {
            final s = e.situacao(p, x.id);
            final st = situacaoEscola(e, p.id, x.id);
            final a = e.avaliacao(p.id, x.id);
            return ListTile(
              contentPadding: const EdgeInsets.only(left: 8),
              title: Text(x.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  EtiquetaGestao(st.rotulo, cor: st.cor),
                  if (a?.finalizada ?? false)
                    EtiquetaGestao(
                      '${fmtDec(a!.nota)} · ${fmtPct(a.percentualFatura, 0)}',
                      cor: corFatura(a.percentualFatura),
                    ),
                  if (s.individual)
                    EtiquetaGestao(
                      'Regra própria: ${s.aberto ? 'aberto' : 'fechado'} até ${fmtData(s.limite)}',
                      cor: CorGestao.roxo,
                    ),
                ],
              ),
              trailing: PopupMenuButton<String>(
                tooltip: 'Ações da escola',
                onSelected: (v) async {
                  if (v == 'ver') detalheAvaliacao(context, ref, a!);
                  if (v == 'regra') await _regra(context, ref, p, x.id);
                  if (v == 'remover') n.removerRegra(p.id, x.id);
                },
                itemBuilder: (_) => [
                  if (a != null)
                    const PopupMenuItem(
                      value: 'ver',
                      child: Text('Ver avaliação'),
                    ),
                  const PopupMenuItem(
                    value: 'regra',
                    child: Text('Regra individual (abrir, fechar, prazo)'),
                  ),
                  if (s.individual)
                    const PopupMenuItem(
                      value: 'remover',
                      child: Text('Remover regra (herdar a global)'),
                    ),
                ],
              ),
            );
          }(),
      ],
    );
  }

  Future<void> _regra(
    BuildContext context,
    WidgetRef ref,
    PeriodoQualidade p,
    String escolaId,
  ) async {
    final s = ref.read(qualidadeProvider).situacao(p, escolaId);
    var aberto = s.aberto;
    var limite = s.limite;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Regra individual da escola'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aberto para esta escola'),
                  value: aberto,
                  onChanged: (v) => set(() => aberto = v),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: limite,
                      firstDate: DateTime(p.ano, p.mes),
                      lastDate: DateTime(p.ano + 1, 12, 31),
                    );
                    if (d != null) set(() => limite = d);
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text('Data limite: ${fmtData(limite)}'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A regra da escola prevalece sobre a do período.',
                  style: TextStyle(color: CorGestao.textSecondary),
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
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      ref
          .read(qualidadeProvider.notifier)
          .regraEscola(p.id, escolaId, aberto: aberto, limite: limite);
    }
  }
}

/// Detalhe da avaliação com o estorno (1237, 1254, 1281 a 1283).
Future<void> detalheAvaliacao(
  BuildContext context,
  WidgetRef ref,
  AvaliacaoQualidade a,
) => showDialog<void>(
  context: context,
  builder: (ctx) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
      child: Consumer(
        builder: (ctx, ref, _) {
          final e = ref.watch(qualidadeProvider);
          final atual = e.avaliacoes.firstWhere((x) => x.id == a.id);
          final p = e.periodo(atual.periodoId)!;
          final escola = escolaPorId(
            ref.watch(escolasRedeProvider),
            atual.escolaId,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(
                  '${escola?.nome ?? atual.escolaId} · ${p.rotulo}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  atual.finalizada
                      ? 'Finalizada em ${_h(atual.finalizadaEm!)} por ${atual.finalizadaPor?.nome}'
                      : 'Rascunho',
                ),
                trailing: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: RespostasAvaliacao(a: atual),
                ),
              ),
              if (atual.finalizada)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: CorGestao.danger,
                      ),
                      onPressed: () => _estornar(ctx, ref, atual),
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: const Text('Estornar avaliação'),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  ),
);

Future<void> _estornar(
  BuildContext context,
  WidgetRef ref,
  AvaliacaoQualidade a,
) async {
  MotivoEstorno? motivo;
  final obs = TextEditingController();
  String? erro;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Estornar avaliação'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Os itens são apagados e a avaliação volta para rascunho, com nota e fatura zeradas. '
                'O período não reabre: para a escola refazer, abra o período ou crie uma regra individual.',
                style: TextStyle(color: CorGestao.textSecondary),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<MotivoEstorno>(
                isExpanded: true,
                initialValue: motivo,
                decoration: const InputDecoration(
                  labelText: 'Tipo de motivo *',
                ),
                items: [
                  for (final m in MotivoEstorno.values)
                    DropdownMenuItem(value: m, child: Text(m.rotulo)),
                ],
                onChanged: (v) => set(() => motivo = v),
              ),
              TextField(
                controller: obs,
                decoration: const InputDecoration(
                  labelText: 'Observação (opcional)',
                ),
              ),
              if (erro != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    erro!,
                    style: const TextStyle(color: CorGestao.danger),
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
            style: FilledButton.styleFrom(backgroundColor: CorGestao.danger),
            onPressed: () {
              final r = ref
                  .read(qualidadeProvider.notifier)
                  .estornar(a.id, motivo, observacao: obs.text);
              if (r == null) {
                Navigator.pop(ctx);
                _avisar(context, 'Avaliação estornada — voltou para rascunho');
              } else {
                set(() => erro = r);
              }
            },
            child: const Text('Estornar'),
          ),
        ],
      ),
    ),
  );
}

/// Respostas por categoria, só leitura (1237, 1262, 1263).
class RespostasAvaliacao extends StatelessWidget {
  const RespostasAvaliacao({super.key, required this.a});
  final AvaliacaoQualidade a;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (a.finalizada)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              EtiquetaGestao(
                'Nota ${fmtDec(a.nota)}',
                cor: corFatura(a.percentualFatura),
              ),
              EtiquetaGestao(
                'Fatura a liberar ${fmtPct(a.percentualFatura, 0)}',
                cor: corFatura(a.percentualFatura),
              ),
              EtiquetaGestao(
                '${a.totalItens} itens avaliados · ${a.somaPontos} pontos',
                cor: CorGestao.textSecondary,
              ),
            ],
          ),
        if (a.respostas.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Sem itens respondidos.'),
          ),
        for (final c in catalogoQualidade)
          if (c.itens.indexed.any(
            (x) => a.respostas.containsKey(chaveItem(c.id, x.$1)),
          )) ...[
            TituloSecao(c.nome),
            for (final (j, it) in c.itens.indexed)
              if (a.respostas[chaveItem(c.id, j)] case final r?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(it)),
                      EtiquetaGestao(r.rotulo, cor: _corConceito(r)),
                    ],
                  ),
                ),
          ],
        if (a.observacao.isNotEmpty) ...[
          const TituloSecao('Observação'),
          Text(a.observacao),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

Color _corConceito(Conceito c) => switch (c) {
  Conceito.otimo => CorGestao.success,
  Conceito.bom => CorGestao.primary,
  Conceito.regular => CorGestao.warning,
  Conceito.ruim => CorGestao.danger,
  Conceito.na => CorGestao.textSecondary,
};

// ── unidades participantes (1226, 1227, 1241 a 1246) ─────────────────────

class _Unidades extends ConsumerStatefulWidget {
  const _Unidades();

  @override
  ConsumerState<_Unidades> createState() => _UnidadesState();
}

class _UnidadesState extends ConsumerState<_Unidades> {
  String _filtro = 'todas';
  String? _periodo;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(qualidadeProvider);
    final n = ref.read(qualidadeProvider.notifier);
    final todas = ref.watch(escolasRedeProvider);
    final pid = _periodo ?? _ultimoPeriodo(e);
    bool passa(EscolaMunicipal x) => switch (_filtro) {
      'liberadas' => e.liberada(x.id),
      'bloqueadas' => !e.liberada(x.id),
      'respondidas' =>
        e.liberada(x.id) &&
            pid != null &&
            situacaoEscola(e, pid, x.id) == SituacaoEscola.respondida,
      'pendentes' =>
        e.liberada(x.id) &&
            pid != null &&
            situacaoEscola(e, pid, x.id) != SituacaoEscola.respondida,
      _ => true,
    };
    final lista = [
      for (final x in todas)
        if (passa(x)) x,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 300,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: dmeGuararapes,
                decoration: const InputDecoration(labelText: 'Departamento'),
                items: [
                  for (final d in nomesDme.entries)
                    DropdownMenuItem(
                      value: d.key,
                      child: Text(d.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (_) {},
              ),
            ),
            if (_filtro == 'respondidas' || _filtro == 'pendentes')
              _SeletorPeriodo(
                valor: pid,
                aoMudar: (v) => setState(() => _periodo = v),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (k, r) in const [
              ('todas', 'Todas'),
              ('liberadas', 'Liberadas'),
              ('bloqueadas', 'Bloqueadas'),
              ('respondidas', 'Respondidas'),
              ('pendentes', 'Pendentes'),
            ])
              ChoiceChip(
                label: Text(r),
                selected: _filtro == k,
                onSelected: (_) => setState(() => _filtro = k),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final x in lista)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(x.nome),
            subtitle: Text(
              e.liberacoes[x.id] == null
                  ? 'Nunca liberada'
                  : '${e.liberada(x.id) ? 'Liberada' : 'Bloqueada'} · por ${e.liberacoes[x.id]!.por.nome} em ${_h(e.liberacoes[x.id]!.em)}',
            ),
            value: e.liberada(x.id),
            onChanged: (v) => n.liberar(x.id, v),
          ),
        const Divider(),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Mínimo de itens avaliados para finalizar (N/A não conta)',
              ),
            ),
            IconButton(
              onPressed: () => n.minimoItens(e.minimoItens - 1),
              icon: const Icon(Icons.remove_rounded),
            ),
            Text('${e.minimoItens}'),
            IconButton(
              onPressed: () => n.minimoItens(e.minimoItens + 1),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }
}

// ── relatórios (1239, 1240, 1276) ────────────────────────────────────────

class _Relatorios extends ConsumerStatefulWidget {
  const _Relatorios();

  @override
  ConsumerState<_Relatorios> createState() => _RelatoriosState();
}

class _RelatoriosState extends ConsumerState<_Relatorios> {
  String? _periodo;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(qualidadeProvider);
    final escolas = escolasLiberadas(e, ref.watch(escolasRedeProvider));
    final pid = _periodo ?? _ultimoPeriodo(e);
    final ps = [...e.periodos]
      ..sort((a, b) => (a.ano * 12 + a.mes).compareTo(b.ano * 12 + b.mes));
    List<AvaliacaoQualidade> fin(String id) => [
      for (final x in escolas)
        if (e.avaliacao(id, x.id)?.finalizada ?? false) e.avaliacao(id, x.id)!,
    ];
    double media(
      List<AvaliacaoQualidade> l,
      double Function(AvaliacaoQualidade) f,
    ) => l.isEmpty ? 0 : l.fold(0.0, (s, a) => s + f(a)) / l.length;
    final porPeriodo = [
      for (final p in ps)
        [
          p.rotulo,
          p.aberto ? 'aberto' : 'fechado',
          '${escolas.length}',
          '${fin(p.id).length}',
          '${escolas.length - fin(p.id).length}',
          fmtDec(media(fin(p.id), (a) => a.nota)),
          fmtPct(media(fin(p.id), (a) => a.percentualFatura), 1),
        ],
    ];
    final porEscola = pid == null
        ? <List<String>>[]
        : [
            for (final x in escolas)
              () {
                final a = e.avaliacao(pid, x.id);
                return [
                  x.nome,
                  situacaoEscola(e, pid, x.id).rotulo,
                  a?.finalizada ?? false ? fmtDec(a!.nota) : '—',
                  a?.finalizada ?? false ? fmtPct(a!.percentualFatura, 0) : '—',
                  a?.finalizada ?? false ? '${a!.totalItens}' : '—',
                ];
              }(),
          ];
    final todas = [for (final p in ps) ...fin(p.id)];
    final porSecretaria = [
      [
        nomesDme[dmeGuararapes]!,
        '${ps.length}',
        '${todas.length}',
        fmtDec(media(todas, (a) => a.nota)),
        fmtPct(media(todas, (a) => a.percentualFatura), 1),
      ],
    ];
    Widget rel(
      String titulo,
      List<String> cols,
      List<List<String>> linhas, {
      Widget? filtro,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardGestao(
        titulo: titulo,
        subtitulo:
            '${linhas.length} linha(s) · percentual gravado na finalização',
        acao: Wrap(
          children: [
            TextButton(
              onPressed: () => exportarTabela(
                titulo,
                cols,
                linhas,
                excel: false,
                unidade: 'Qualidade dos serviços',
              ),
              child: const Text('PDF'),
            ),
            TextButton(
              onPressed: () => exportarTabela(
                titulo,
                cols,
                linhas,
                excel: true,
                unidade: 'Qualidade dos serviços',
              ),
              child: const Text('Excel'),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?filtro,
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 32,
                dataRowMaxHeight: 40,
                columns: [for (final c in cols) DataColumn(label: Text(c))],
                rows: [
                  for (final l in linhas)
                    DataRow(cells: [for (final v in l) DataCell(Text(v))]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rel('Consolidado por período', const [
          'Período',
          'Situação',
          'Liberadas',
          'Respondidas',
          'Pendentes',
          'Média',
          'Fatura média',
        ], porPeriodo),
        rel(
          'Consolidado por escola',
          const ['Escola', 'Situação', 'Nota', 'Fatura', 'Itens'],
          porEscola,
          filtro: Align(
            alignment: Alignment.centerLeft,
            child: _SeletorPeriodo(
              valor: pid,
              aoMudar: (v) => setState(() => _periodo = v),
            ),
          ),
        ),
        rel('Consolidado por Secretaria', const [
          'Departamento',
          'Períodos',
          'Avaliações',
          'Média',
          'Fatura média',
        ], porSecretaria),
      ],
    );
  }
}

// ── histórico (1236, 1251, 1288, 1299 a 1301) ────────────────────────────

class _Historico extends ConsumerStatefulWidget {
  const _Historico();

  @override
  ConsumerState<_Historico> createState() => _HistoricoState();
}

class _HistoricoState extends ConsumerState<_Historico> {
  String? _periodo;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(qualidadeProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final l = [
      for (final h in e.historico)
        if (_periodo == null || h.periodoId == _periodo) h,
    ]..sort((a, b) => b.em.compareTo(a.em));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todos os períodos'),
              selected: _periodo == null,
              onSelected: (_) => setState(() => _periodo = null),
            ),
            for (final p in e.periodos)
              ChoiceChip(
                label: Text(p.rotulo),
                selected: _periodo == p.id,
                onSelected: (_) => setState(() => _periodo = p.id),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final h in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              h.escolaId == null ? Icons.public_rounded : Icons.school_outlined,
              color: CorGestao.textSecondary,
            ),
            title: Text(
              '${e.periodo(h.periodoId)?.rotulo ?? h.periodoId} · ${h.acao}${h.escolaId == null ? ' (global)' : ' · ${escolaPorId(escolas, h.escolaId!)?.nome ?? h.escolaId}'}',
            ),
            subtitle: Text(
              [
                '${_h(h.em)} · ${h.por.nome} (CPF ${h.por.cpf})',
                if (h.antes.isNotEmpty || h.depois.isNotEmpty)
                  'situação: ${h.antes.isEmpty ? '—' : h.antes} → ${h.depois.isEmpty ? '—' : h.depois}',
                if (h.limiteAntes != null || h.limiteDepois != null)
                  'data limite: ${h.limiteAntes == null ? '—' : fmtData(h.limiteAntes!)} → ${h.limiteDepois == null ? '—' : fmtData(h.limiteDepois!)}',
                if (h.motivo.isNotEmpty) 'motivo: ${h.motivo}',
              ].join('\n'),
            ),
          ),
      ],
    );
  }
}

// ── área da escola (1223, 1243, 1256 a 1265, 1303) ───────────────────────

class _AreaEscola extends ConsumerWidget {
  const _AreaEscola();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(qualidadeProvider);
    final escola = escolaPorId(
      ref.watch(escolasRedeProvider),
      u.escolaId ?? '',
    );
    final agora = DateTime.now();
    final ps = [...e.periodos]
      ..sort((a, b) => (b.ano * 12 + b.mes).compareTo(a.ano * 12 + a.mes));
    return PaginaGestao(
      titulo: 'Qualidade dos serviços',
      subtitulo:
          '${escola?.nome ?? ''} · avaliação mensal da limpeza terceirizada',
      children: [
        if (!e.liberada(u.escolaId ?? ''))
          const VazioGestao(
            titulo: 'Unidade não liberada',
            texto: 'A Secretaria ainda não liberou esta unidade para avaliar a limpeza terceirizada.',
            icone: Icons.lock_outline_rounded,
          )
        else
          for (final p in ps)
            () {
              final s = e.situacao(p, u.escolaId!);
              final a = e.avaliacao(p.id, u.escolaId!);
              final bloqueio = e.bloqueio(p.id, u.escolaId!, agora);
              final pode = bloqueio == null && !(a?.finalizada ?? false);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardGestao(
                  titulo: p.rotulo,
                  subtitulo:
                      '${s.aberto ? 'Aberto' : 'Fechado'} · limite ${fmtData(s.limite)}${s.individual ? ' (prazo próprio da escola)' : ''}',
                  icone: Icons.cleaning_services_rounded,
                  corIcone: a?.finalizada ?? false
                      ? corFatura(a!.percentualFatura)
                      : CorGestao.primary,
                  onTap: a != null || pode
                      ? () => context.go('/qualidade/avaliar/${p.id}')
                      : null,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      EtiquetaGestao(
                        a?.status.rotulo ?? 'Não iniciada',
                        cor: a?.finalizada ?? false
                            ? CorGestao.success
                            : a == null
                            ? CorGestao.textSecondary
                            : CorGestao.warning,
                      ),
                      if (a?.finalizada ?? false) ...[
                        EtiquetaGestao(
                          'Nota ${fmtDec(a!.nota)}',
                          cor: corFatura(a.percentualFatura),
                        ),
                        EtiquetaGestao(
                          'Fatura ${fmtPct(a.percentualFatura, 0)}',
                          cor: corFatura(a.percentualFatura),
                        ),
                      ],
                      if (pode)
                        FilledButton.tonal(
                          onPressed: () =>
                              context.go('/qualidade/avaliar/${p.id}'),
                          child: Text(
                            a == null ? 'Preencher' : 'Continuar rascunho',
                          ),
                        )
                      else if (!(a?.finalizada ?? false))
                        Text(
                          bloqueio ?? '',
                          style: const TextStyle(
                            color: CorGestao.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }(),
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Questionário mensal da escola (1259 a 1269, 1306, 1307).
class QuestionarioQualidadeScreen extends ConsumerStatefulWidget {
  const QuestionarioQualidadeScreen({super.key, required this.periodoId});
  final String periodoId;

  @override
  ConsumerState<QuestionarioQualidadeScreen> createState() =>
      _QuestionarioState();
}

class _QuestionarioState extends ConsumerState<QuestionarioQualidadeScreen> {
  // carrega o rascunho que já existir (1259)
  late final Map<String, Conceito> _r = {
    ...?ref
        .read(qualidadeProvider)
        .avaliacao(
          widget.periodoId,
          ref.read(usuarioGestaoProvider).escolaId ?? '',
        )
        ?.respostas,
  };
  late final _obs = TextEditingController(
    text: ref
        .read(qualidadeProvider)
        .avaliacao(
          widget.periodoId,
          ref.read(usuarioGestaoProvider).escolaId ?? '',
        )
        ?.observacao,
  );

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(qualidadeProvider);
    final esc = u.escolaId ?? '';
    final p = e.periodo(widget.periodoId);
    final a = e.avaliacao(widget.periodoId, esc);
    final escola = escolaPorId(ref.watch(escolasRedeProvider), esc);
    if (p == null || !e.liberada(esc)) {
      return const PaginaGestao(
        titulo: 'Avaliação indisponível',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Período inexistente ou unidade não liberada',
            icone: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    final bloqueio = e.bloqueio(p.id, esc, DateTime.now());
    final soLeitura = (a?.finalizada ?? false) || bloqueio != null;
    final n = calcularNota(_r);
    final n0 = n.total == 0 ? 0.0 : n.nota;
    return PaginaGestao(
      titulo: 'Avaliação de ${p.rotulo}',
      subtitulo: '${escola?.nome ?? esc} · limpeza e conservação',
      voltar: true,
      children: [
        if (soLeitura && a != null)
          RespostasAvaliacao(a: a)
        else if (soLeitura)
          VazioGestao(
            titulo: bloqueio ?? 'Indisponível',
            icone: Icons.lock_clock_outlined,
          )
        else ...[
          CardGestao(
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                EtiquetaGestao(
                  '${n.total} de no mínimo ${e.minimoItens} itens avaliados',
                  cor: n.total >= e.minimoItens
                      ? CorGestao.success
                      : CorGestao.warning,
                ),
                EtiquetaGestao(
                  'Prévia: nota ${fmtDec(n0)} → fatura ${fmtPct(percentualFatura(n0), 0)}',
                  cor: corFatura(percentualFatura(n0)),
                ),
                const Text(
                  'Ótimo 100 · Bom 80 · Regular 50 · Ruim 30 · N/A fora da conta',
                  style: TextStyle(
                    fontSize: 12,
                    color: CorGestao.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          for (final c in catalogoQualidade) ...[
            TituloSecao(c.nome),
            CardGestao(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(
                children: [
                  for (final (j, it) in c.itens.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            it,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final k in Conceito.values)
                                ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(k.rotulo),
                                  selected: _r[chaveItem(c.id, j)] == k,
                                  selectedColor: _corConceito(k)
                                      .withValues(alpha: .18),
                                  onSelected: (v) => setState(
                                    () => v
                                        ? _r[chaveItem(c.id, j)] = k
                                        : _r.remove(chaveItem(c.id, j)),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _obs,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Observações para a Secretaria',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: () => _avisar(
                  context,
                  ref
                          .read(qualidadeProvider.notifier)
                          .salvarRascunho(
                            p.id,
                            esc,
                            _r,
                            observacao: _obs.text,
                          ) ??
                      'Rascunho salvo',
                ),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Salvar rascunho'),
              ),
              FilledButton.icon(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Finalizar avaliação?'),
                      content: Text(
                        'Nota ${fmtDec(n0)} → ${fmtPct(percentualFatura(n0), 0)} da fatura. Depois de finalizar, só a Secretaria pode estornar.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Voltar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Finalizar'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || !context.mounted) return;
                  final r = ref
                      .read(qualidadeProvider.notifier)
                      .finalizar(p.id, esc, _r, observacao: _obs.text);
                  _avisar(context, r ?? 'Avaliação finalizada');
                },
                icon: const Icon(Icons.task_alt_rounded, size: 18),
                label: const Text('Finalizar'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }
}
