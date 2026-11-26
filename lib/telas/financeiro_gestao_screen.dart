import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';

enum _Aba { orcamento, pagar, receber }

enum _Filtro {
  abertas('Em aberto'),
  vencidas('Vencidas'),
  quitadas('Quitadas'),
  todas('Todas');

  const _Filtro(this.rotulo);
  final String rotulo;
}

Color corDaSituacao(SituacaoConta s) => switch (s) {
  SituacaoConta.vencida => CorGestao.danger,
  SituacaoConta.vencendo => CorGestao.warning,
  SituacaoConta.aberta => CorGestao.primary,
  SituacaoConta.paga || SituacaoConta.recebida => CorGestao.success,
};

/// Financeiro da educação: orçamento (orçado x liquidado) e as contas a
/// pagar e a receber do dia a dia.
class FinanceiroGestaoScreen extends ConsumerStatefulWidget {
  const FinanceiroGestaoScreen({super.key, this.aba});

  /// orcamento, pagar ou receber (vem da URL).
  final String? aba;

  @override
  ConsumerState<FinanceiroGestaoScreen> createState() =>
      _FinanceiroGestaoScreenState();
}

class _FinanceiroGestaoScreenState
    extends ConsumerState<FinanceiroGestaoScreen> {
  late var _aba = _Aba.values.firstWhere(
    (a) => a.name == widget.aba,
    orElse: () => _Aba.orcamento,
  );
  var _filtro = _Filtro.abertas;
  var _busca = '';

  @override
  Widget build(BuildContext context) {
    return PaginaGestao(
      titulo: 'Financeiro',
      subtitulo: 'Orçamento da educação e contas a pagar e a receber',
      acoes: [
        FilledButton.icon(
          onPressed: () => context.go(
            '/financeiro/nova?tipo='
            '${_aba == _Aba.receber ? 'receber' : 'pagar'}',
          ),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Lançar conta'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go(
            _aba == _Aba.orcamento
                ? '/relatorios/fundeb'
                : '/relatorios/contas',
          ),
          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
          label: Text(
            _aba == _Aba.orcamento ? 'Relatório SIOPE' : 'Relatório de contas',
          ),
        ),
      ],
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<_Aba>(
            segments: const [
              ButtonSegment(
                value: _Aba.orcamento,
                label: Text('Orçamento'),
                icon: Icon(Icons.account_balance_rounded),
              ),
              ButtonSegment(
                value: _Aba.pagar,
                label: Text('A pagar'),
                icon: Icon(Icons.north_east_rounded),
              ),
              ButtonSegment(
                value: _Aba.receber,
                label: Text('A receber'),
                icon: Icon(Icons.south_west_rounded),
              ),
            ],
            selected: {_aba},
            onSelectionChanged: (s) => setState(() {
              _aba = s.first;
              _filtro = _Filtro.abertas;
            }),
          ),
        ),
        const SizedBox(height: 14),
        if (_aba == _Aba.orcamento)
          const _Orcamento()
        else
          _Contas(
            key: ValueKey(_aba),
            tipo: _aba == _Aba.pagar ? TipoConta.pagar : TipoConta.receber,
            filtro: _filtro,
            busca: _busca,
            mudarFiltro: (f) => setState(() => _filtro = f),
            mudarBusca: (b) => setState(() => _busca = b),
          ),
      ],
    );
  }
}

// ── contas ──────────────────────────────────────────────────────────────

class _Contas extends ConsumerWidget {
  const _Contas({
    super.key,
    required this.tipo,
    required this.filtro,
    required this.busca,
    required this.mudarFiltro,
    required this.mudarBusca,
  });
  final TipoConta tipo;
  final _Filtro filtro;
  final String busca;
  final ValueChanged<_Filtro> mudarFiltro;
  final ValueChanged<String> mudarBusca;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoje = ref.watch(hojeGestaoProvider);
    final todas = ref.watch(contasProvider);
    final escolas = ref.watch(escolasProvider);
    final doTipo = todas.where((c) => c.tipo == tipo).toList();
    final pagar = tipo == TipoConta.pagar;
    double soma(Iterable<ContaFinanceira> l) =>
        l.fold(0.0, (s, c) => s + c.valor);
    final abertas = doTipo.where((c) => !c.quitada);
    final vencidas = doTipo.where(
      (c) => c.situacao(hoje) == SituacaoConta.vencida,
    );
    final semana = doTipo.where(
      (c) => c.situacao(hoje) == SituacaoConta.vencendo,
    );
    final noMes = doTipo.where(
      (c) =>
          c.quitadaEm != null &&
          c.quitadaEm!.month == hoje.month &&
          c.quitadaEm!.year == hoje.year,
    );

    // fluxo dos próximos 30 dias (as duas pontas)
    final limite = hoje.add(const Duration(days: 30));
    final em30 = todas.where(
      (c) => !c.quitada && !c.vencimento.isAfter(limite),
    );
    final sai = soma(em30.where((c) => c.tipo == TipoConta.pagar));
    final entra = soma(em30.where((c) => c.tipo == TipoConta.receber));

    final b = busca.toLowerCase();
    final lista =
        [
          for (final c in doTipo)
            if ((b.isEmpty ||
                    c.descricao.toLowerCase().contains(b) ||
                    c.favorecido.toLowerCase().contains(b) ||
                    c.fonte.toLowerCase().contains(b) ||
                    c.documento.toLowerCase().contains(b)) &&
                switch (filtro) {
                  _Filtro.abertas => !c.quitada,
                  _Filtro.vencidas => c.situacao(hoje) == SituacaoConta.vencida,
                  _Filtro.quitadas => c.quitada,
                  _Filtro.todas => true,
                })
              c,
        ]..sort(
          (x, y) => filtro == _Filtro.quitadas
              ? y.quitadaEm!.compareTo(x.quitadaEm!)
              : x.vencimento.compareTo(y.vencimento),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradeGestao(
          larguraCard: 180,
          maxColunas: 4,
          children: [
            IndicadorGestao(
              rotulo: pagar ? 'A pagar em aberto' : 'A receber',
              valor: soma(abertas),
              formato: fmtReaisCurto,
              detalhe:
                  '${abertas.length} lançamento'
                  '${abertas.length == 1 ? '' : 's'}',
              icone: pagar
                  ? Icons.north_east_rounded
                  : Icons.south_west_rounded,
              onTap: () => mudarFiltro(_Filtro.abertas),
            ),
            IndicadorGestao(
              rotulo: pagar ? 'Vencidas' : 'Atrasadas',
              valor: soma(vencidas),
              formato: fmtReaisCurto,
              detalhe: vencidas.isEmpty
                  ? 'Nada em atraso'
                  : '${vencidas.length} em atraso',
              icone: Icons.error_outline_rounded,
              cor: CorGestao.danger,
              corValor: vencidas.isEmpty ? null : CorGestao.danger,
              onTap: () => mudarFiltro(_Filtro.vencidas),
            ),
            IndicadorGestao(
              rotulo: 'Próximos 7 dias',
              valor: soma(semana),
              formato: fmtReaisCurto,
              detalhe:
                  '${semana.length} vencimento'
                  '${semana.length == 1 ? '' : 's'}',
              icone: Icons.schedule_rounded,
              cor: CorGestao.warning,
            ),
            IndicadorGestao(
              rotulo: pagar ? 'Pago no mês' : 'Recebido no mês',
              valor: soma(noMes),
              formato: fmtReaisCurto,
              icone: Icons.check_circle_rounded,
              cor: CorGestao.success,
              onTap: () => mudarFiltro(_Filtro.quitadas),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Entrada(
          indice: 4,
          child: CardGestao(
            titulo: 'Próximos 30 dias',
            subtitulo: 'O que vence até ${fmtData(limite)}, pagar e receber',
            icone: Icons.swap_vert_rounded,
            child: Wrap(
              spacing: 28,
              runSpacing: 12,
              children: [
                _Valor('Entra', entra, CorGestao.success),
                _Valor('Sai', sai, CorGestao.danger),
                _Valor(
                  'Saldo',
                  entra - sai,
                  entra >= sai ? CorGestao.primary : CorGestao.danger,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          decoration: InputDecoration(
            hintText: pagar
                ? 'Buscar por descrição, fornecedor, fonte ou NF'
                : 'Buscar por descrição, órgão ou fonte',
            prefixIcon: const Icon(Icons.search_rounded),
          ),
          onChanged: (v) => mudarBusca(v.trim()),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in _Filtro.values)
              ChoiceChip(
                label: Text(f.rotulo),
                selected: filtro == f,
                onSelected: (_) => mudarFiltro(f),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (lista.isEmpty)
          VazioGestao(
            titulo: filtro == _Filtro.vencidas
                ? 'Nenhuma conta vencida'
                : 'Nenhuma conta aqui',
            texto: 'Troque o filtro ou lance uma conta nova.',
            icone: Icons.inbox_rounded,
          )
        else
          GradeGestao(
            key: ValueKey('$tipo|$filtro|$busca'),
            larguraCard: 340,
            alturaCard: CartaoConta.altura,
            children: [
              for (final c in lista)
                CartaoConta(
                  conta: c,
                  hoje: hoje,
                  escola: c.escolaId == null
                      ? null
                      : escolaPorId(escolas, c.escolaId!)?.nomeCurto,
                ),
            ],
          ),
        const AvisoExemplo(
          'Lançamentos de exemplo. Na operação de verdade, as contas vêm do '
          'sistema contábil da Prefeitura (empenho, liquidação e pagamento).',
        ),
      ],
    );
  }
}

class _Valor extends StatelessWidget {
  const _Valor(this.rotulo, this.valor, this.cor);
  final String rotulo;
  final double valor;
  final Color cor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        rotulo,
        style: const TextStyle(
          fontSize: 12,
          color: CorGestao.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(
        fmtReais(valor),
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: cor),
      ),
    ],
  );
}

/// Cartão da conta, sempre do mesmo tamanho.
class CartaoConta extends ConsumerWidget {
  const CartaoConta({
    super.key,
    required this.conta,
    required this.hoje,
    this.escola,
  });
  final ContaFinanceira conta;
  final DateTime hoje;
  final String? escola;

  static const altura = 196.0;

  Future<void> _quitar(BuildContext context, WidgetRef ref) async {
    final c = conta;
    final pagar = c.tipo == TipoConta.pagar;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(pagar ? 'Marcar como paga?' : 'Confirmar recebimento?'),
        content: Text(
          '${c.descricao}\n${fmtReais(c.valor, centavos: true)} · '
          '${c.favorecido}\n\nA data de hoje fica registrada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(pagar ? 'Marcar como paga' : 'Confirmar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    ref.read(contasRedeProvider.notifier).quitar(c.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(pagar ? 'Conta paga' : 'Recebimento confirmado'),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = conta;
    final sit = c.situacao(hoje);
    final cor = corDaSituacao(sit);
    final dias = c.vencimento
        .difference(DateTime(hoje.year, hoje.month, hoje.day))
        .inDays;
    final quando = c.quitada
        ? '${c.tipo == TipoConta.pagar ? 'Paga' : 'Recebida'} em '
              '${fmtData(c.quitadaEm!)}'
        : dias == 0
        ? 'Vence hoje'
        : dias < 0
        ? 'Venceu há ${-dias} dia${dias == -1 ? '' : 's'}'
        : 'Vence em ${fmtData(c.vencimento)}';
    return CardGestao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EtiquetaGestao(sit.rotulo, cor: cor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  quando,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sit == SituacaoConta.vencida
                        ? CorGestao.danger
                        : CorGestao.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: Text(
              c.descricao,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, height: 1.2),
            ),
          ),
          Text(
            c.favorecido,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: CorGestao.textSecondary,
            ),
          ),
          Text(
            [
              c.fonte,
              if (c.documento.isNotEmpty) c.documento,
              ?escola,
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: CorGestao.textSecondary,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fmtReais(c.valor, centavos: true),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              if (!c.quitada)
                TextButton.icon(
                  onPressed: () => _quitar(context, ref),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(c.tipo == TipoConta.pagar ? 'Pagar' : 'Recebido'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── orçamento ───────────────────────────────────────────────────────────

class _Orcamento extends ConsumerWidget {
  const _Orcamento();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final despesas = ref.watch(despesasProvider);
    final m = ref.watch(metricasRedeProvider);
    final orcado = despesas.fold(0.0, (s, d) => s + d.valorOrcado);
    final liquidado = despesas.fold(0.0, (s, d) => s + d.valorLiquidado);
    const cores = [
      CorGestao.primary,
      CorGestao.laranja,
      CorGestao.ciano,
      CorGestao.roxo,
      CorGestao.success,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradeGestao(
          larguraCard: 165,
          maxColunas: 3,
          children: [
            IndicadorGestao(
              rotulo: 'Orçado',
              valor: orcado,
              formato: fmtReaisCurto,
              icone: Icons.account_balance_rounded,
            ),
            IndicadorGestao(
              rotulo: 'Liquidado',
              valor: liquidado,
              formato: fmtReaisCurto,
              detalhe: '${fmtPct(liquidado / orcado * 100)} executado',
              icone: Icons.payments_rounded,
              cor: CorGestao.success,
            ),
            IndicadorGestao(
              rotulo: 'Gasto por matrícula',
              valor: liquidado / m.matriculas,
              formato: (v) => fmtReais(v),
              detalhe: 'No ano, até agora',
              icone: Icons.person_rounded,
              cor: CorGestao.roxo,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Entrada(
          indice: 3,
          child: CardGestao(
            titulo: 'Divisão do que foi liquidado',
            icone: Icons.pie_chart_rounded,
            child: Rosca(
              centro: fmtReaisCurto(liquidado),
              legendaCentro: 'liquidado',
              tamanho: 170,
              formato: fmtReaisCurto,
              fatias: [
                for (final (i, d) in despesas.indexed)
                  Fatia(d.categoria, d.valorLiquidado, cores[i % cores.length]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Entrada(
          indice: 4,
          child: CardGestao(
            titulo: 'Execução por categoria',
            subtitulo: 'Barra: liquidado sobre o orçado',
            icone: Icons.bar_chart_rounded,
            child: BarrasHorizontais(
              maximo: 100,
              itens: [
                for (final (i, d) in despesas.indexed)
                  ItemBarra(
                    '${d.categoria} · ${d.fonte}',
                    d.execucao * 100,
                    texto:
                        '${fmtPct(d.execucao * 100, 0)} · '
                        '${fmtReaisCurto(d.valorLiquidado)}',
                    cor: cores[i % cores.length],
                  ),
              ],
            ),
          ),
        ),
        const AvisoExemplo(
          'Valores de exemplo. Para a prestação de contas use os dados do '
          'sistema contábil da Prefeitura e do SIOPE.',
        ),
      ],
    );
  }
}
