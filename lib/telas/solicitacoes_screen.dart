import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../exportar/baixar.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../mascaras.dart';
import '../navegacao.dart';
import '../widgets_gestao.dart';
import '../widgets_kanban.dart';
import 'cadastros_gestao.dart';

Color corDoStatus(StatusSolicitacao s) => switch (s) {
  StatusSolicitacao.enviada => CorGestao.primary,
  StatusSolicitacao.emAnalise => CorGestao.ciano,
  StatusSolicitacao.ajustes => CorGestao.warning,
  StatusSolicitacao.aprovada => CorGestao.success,
  StatusSolicitacao.emExecucao => CorGestao.roxo,
  StatusSolicitacao.concluida => CorGestao.textSecondary,
  StatusSolicitacao.recusada => CorGestao.danger,
};

Color corPrioridade(PrioridadeSolicitacao p) => switch (p) {
  PrioridadeSolicitacao.urgente => CorGestao.danger,
  PrioridadeSolicitacao.alta => CorGestao.laranja,
  PrioridadeSolicitacao.media => CorGestao.warning,
  PrioridadeSolicitacao.baixa => CorGestao.success,
};

IconData iconeCategoria(CategoriaSolicitacao c) => switch (c) {
  CategoriaSolicitacao.manutencao => Icons.home_repair_service_rounded,
  CategoriaSolicitacao.limpeza => Icons.cleaning_services_rounded,
  CategoriaSolicitacao.terceiros => Icons.engineering_rounded,
  CategoriaSolicitacao.compra => Icons.shopping_cart_rounded,
  CategoriaSolicitacao.outro => Icons.more_horiz_rounded,
};

/// Abre o seletor de arquivo (PDF ou foto do orçamento). Provider pra trocar
/// nos testes.
final escolherAnexoProvider = Provider<Future<(String, Uint8List)?> Function()>(
  (ref) => () async {
    final arquivos = await FilePicker.pickFiles(
      dialogTitle: 'Escolha o orçamento',
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (arquivos.isEmpty) return null;
    final f = arquivos.first;
    return (f.name, await f.readAsBytes());
  },
);

/// Itens que pesam na segurança e no acesso: aparecem em vermelho.
const itensCriticos = {
  ItemInfra.avcb,
  ItemInfra.acessibilidade,
  ItemInfra.banheiroAcessivel,
  ItemInfra.agua,
  ItemInfra.energia,
  ItemInfra.esgoto,
};

Color corDaInfra(double atendida) => atendida >= .95
    ? CorGestao.success
    : atendida >= .8
    ? CorGestao.warning
    : CorGestao.danger;

enum _Aba { solicitacoes, infraestrutura }

enum _Filtro {
  pendentes('Aguardando a Secretaria'),
  ajustes('Devolvidas'),
  andamento('Verba liberada'),
  concluidas('Concluídas'),
  recusadas('Recusadas'),
  todas('Todas');

  const _Filtro(this.rotulo);
  final String rotulo;

  bool aceita(StatusSolicitacao s) => switch (this) {
    pendentes => s.pendenteSecretaria,
    ajustes => s == StatusSolicitacao.ajustes,
    andamento =>
      s == StatusSolicitacao.aprovada || s == StatusSolicitacao.emExecucao,
    concluidas => s == StatusSolicitacao.concluida,
    recusadas => s == StatusSolicitacao.recusada,
    todas => true,
  };
}

/// Solicitações das escolas à Secretaria (serviço, manutenção, compra) e a
/// infraestrutura de cada unidade (itens do Censo).
class SolicitacoesScreen extends ConsumerStatefulWidget {
  const SolicitacoesScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<SolicitacoesScreen> createState() => _SolicitacoesScreenState();
}

class _SolicitacoesScreenState extends ConsumerState<SolicitacoesScreen> {
  late var _aba = widget.aba == 'infraestrutura'
      ? _Aba.infraestrutura
      : _Aba.solicitacoes;
  // a Secretaria abre no que espera por ela; a escola vê tudo que mandou
  late var _filtro = ref.read(escopoEscolaProvider) == null
      ? _Filtro.pendentes
      : _Filtro.todas;
  String? _escola;
  ItemInfra? _falta;
  bool? _kanban;

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final todas = ref.watch(solicitacoesProvider);
    final daRede = ref.watch(escopoEscolaProvider) == null;
    final doFiltro = [
      for (final s in todas)
        if (_escola == null || s.escolaId == _escola) s,
    ];
    final lista =
        [
          for (final s in doFiltro)
            if (_filtro.aceita(s.status)) s,
        ]..sort((a, b) {
          final p = b.prioridade.index.compareTo(a.prioridade.index);
          return p != 0 ? p : b.dataAbertura.compareTo(a.dataAbertura);
        });
    int conta(bool Function(StatusSolicitacao) f) =>
        doFiltro.where((s) => f(s.status)).length;
    final liberado = doFiltro.fold(0.0, (t, s) => t + (s.valorLiberado ?? 0));
    final aguardando = doFiltro.where((s) => s.status.pendenteSecretaria);
    final kanban = _kanban ?? MediaQuery.sizeOf(context).width >= 900;
    final u = ref.watch(usuarioGestaoProvider);

    return PaginaGestao(
      titulo: 'Solicitações',
      subtitulo: daRede
          ? 'Pedidos das escolas à Secretaria: serviço, manutenção e compra'
          : 'Pedidos à Secretaria de Educação: serviço, manutenção e compra',
      acoes: [
        BotaoCadastrar(
          rotulo: 'Nova solicitação',
          rota: _escola == null
              ? '/solicitacoes/nova'
              : '/solicitacoes/nova?escola=$_escola',
        ),
        OutlinedButton.icon(
          onPressed: () => context.go(
            _aba == _Aba.infraestrutura
                ? '/relatorios/infraestrutura'
                : '/relatorios/solicitacoes',
          ),
          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
          label: const Text('Relatório'),
        ),
      ],
      children: [
        GradeGestao(
          larguraCard: 165,
          maxColunas: 4,
          children: [
            IndicadorGestao(
              rotulo: 'Aguardando a Secretaria',
              valor: aguardando.length.toDouble(),
              detalhe:
                  '${fmtReais(aguardando.fold(0.0, (t, s) => t + s.custoEstimado))} '
                  'estimados',
              icone: Icons.inbox_rounded,
              onTap: () => setState(() {
                _aba = _Aba.solicitacoes;
                _filtro = _Filtro.pendentes;
              }),
            ),
            IndicadorGestao(
              rotulo: 'Devolvidas',
              valor: conta((s) => s == StatusSolicitacao.ajustes).toDouble(),
              detalhe: 'esperando ajuste da escola',
              icone: Icons.undo_rounded,
              cor: CorGestao.warning,
              onTap: () => setState(() {
                _aba = _Aba.solicitacoes;
                _filtro = _Filtro.ajustes;
              }),
            ),
            IndicadorGestao(
              rotulo: 'Verba liberada',
              valor: liberado,
              formato: fmtReaisCurto,
              detalhe:
                  '${conta((s) => s == StatusSolicitacao.aprovada || s == StatusSolicitacao.emExecucao)} '
                  'em andamento',
              icone: Icons.payments_rounded,
              cor: CorGestao.success,
              onTap: () => setState(() {
                _aba = _Aba.solicitacoes;
                _filtro = _Filtro.andamento;
              }),
            ),
            IndicadorGestao(
              rotulo: 'Concluídas',
              valor: conta((s) => s == StatusSolicitacao.concluida).toDouble(),
              detalhe:
                  '${conta((s) => s == StatusSolicitacao.recusada)} '
                  'recusadas',
              icone: Icons.task_alt_rounded,
              cor: CorGestao.textSecondary,
              onTap: () => setState(() {
                _aba = _Aba.solicitacoes;
                _filtro = _Filtro.concluidas;
              }),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SegmentedButton<_Aba>(
          segments: [
            ButtonSegment(
              value: _Aba.solicitacoes,
              label: Text('Solicitações (${aguardando.length})'),
              icon: const Icon(Icons.inbox_rounded),
            ),
            const ButtonSegment(
              value: _Aba.infraestrutura,
              label: Text('Infraestrutura'),
              icon: Icon(Icons.foundation_rounded),
            ),
          ],
          selected: {_aba},
          onSelectionChanged: (s) => setState(() => _aba = s.first),
        ),
        const SizedBox(height: 14),
        if (_aba == _Aba.solicitacoes) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.view_list_rounded),
                    label: Text('Lista'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.view_kanban_outlined),
                    label: Text('Kanban'),
                  ),
                ],
                selected: {kanban},
                onSelectionChanged: (v) => setState(() => _kanban = v.first),
              ),
              if (!kanban)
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
          if (kanban)
            QuadroKanban<Solicitacao>(
              colunas: [
                for (final st in StatusSolicitacao.values)
                  ColunaKanban(st.name, st.rotulo, corDoStatus(st)),
              ],
              itens: [...doFiltro]
                ..sort(
                  (a, b) => b.prioridade.index.compareTo(a.prioridade.index),
                ),
              colunaDe: (s) => s.status.name,
              destinos: (s) => {
                for (final d in destinosSolicitacao(
                  daRede: daRede,
                  secretario: u.secretarioEducacao,
                  s: s,
                ))
                  d.name,
              },
              aoMover: (s, d) => moverSolicitacao(
                context,
                ref,
                s,
                StatusSolicitacao.values.byName(d),
              ),
              aoTocar: (s) => context.go('/solicitacoes/${s.id}'),
              cartao: (s) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        iconeCategoria(s.categoria),
                        size: 15,
                        color: CorGestao.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          s.categoria.rotulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: CorGestao.textSecondary,
                          ),
                        ),
                      ),
                      EtiquetaGestao(
                        s.prioridade.rotulo,
                        cor: corPrioridade(s.prioridade),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (daRede)
                    Text(
                      escolaPorId(escolas, s.escolaId)?.nome ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: CorGestao.primary,
                      ),
                    ),
                  Text(
                    '${s.valorLiberado != null ? '${fmtReais(s.valorLiberado!)} liberados' : '${fmtReais(s.custoEstimado)} estimados'} · ${fmtData(s.dataAbertura)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else if (lista.isEmpty)
            VazioGestao(
              titulo: 'Nenhuma solicitação aqui',
              texto: daRede
                  ? 'Tente outro filtro.'
                  : 'Precisa de um serviço, conserto ou compra? Abra uma '
                        'solicitação pra Secretaria.',
              icone: Icons.inbox_rounded,
            )
          else
            GradeGestao(
              key: ValueKey('$_filtro|$_escola'),
              larguraCard: 360,
              alturaCard: 196,
              children: [
                for (final s in lista)
                  CartaoSolicitacao(
                    solicitacao: s,
                    escola: daRede
                        ? escolaPorId(escolas, s.escolaId)?.nome
                        : null,
                  ),
              ],
            ),
        ] else
          ..._infraestrutura(escolas, todas),
      ],
    );
  }

  List<Widget> _infraestrutura(
    List<EscolaMunicipal> escolas,
    List<Solicitacao> solicitacoes,
  ) {
    int sem(ItemInfra i) =>
        escolas.where((e) => e.infraFaltando.contains(i)).length;
    final faltam = [
      for (final i in ItemInfra.values)
        if (sem(i) > 0) i,
    ]..sort((a, b) => sem(b).compareTo(sem(a)));
    final lista = [
      for (final e in escolas)
        if (_falta == null || e.infraFaltando.contains(_falta)) e,
    ]..sort((a, b) => a.infraAtendida.compareTo(b.infraAtendida));
    return [
      if (faltam.isNotEmpty) ...[
        Entrada(
          child: CardGestao(
            titulo: escolas.length == 1
                ? 'O que falta na unidade'
                : 'O que mais falta na rede',
            subtitulo: 'Itens do Censo Escolar · toque pra filtrar',
            icone: Icons.bar_chart_rounded,
            child: BarrasHorizontais(
              maximo: escolas.length.toDouble(),
              itens: [
                for (final i in faltam.take(6))
                  ItemBarra(
                    i.nome,
                    sem(i).toDouble(),
                    texto: '${sem(i)} de ${escolas.length}',
                    cor: itensCriticos.contains(i)
                        ? CorGestao.danger
                        : CorGestao.warning,
                    onTap: () => setState(() => _falta = i),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todas as unidades'),
              selected: _falta == null,
              onSelected: (_) => setState(() => _falta = null),
            ),
            for (final i in faltam.take(5))
              ChoiceChip(
                label: Text(
                  'Sem ${i.nome[0].toLowerCase()}${i.nome.substring(1)}',
                ),
                selected: _falta == i,
                onSelected: (_) => setState(() => _falta = i),
              ),
          ],
        ),
        const SizedBox(height: 14),
      ],
      GradeGestao(
        key: ValueKey(_falta),
        larguraCard: 330,
        alturaCard: CartaoInfra.altura,
        children: [
          for (final e in lista)
            CartaoInfra(
              escola: e,
              solicitacoesAbertas: solicitacoes
                  .where((s) => s.escolaId == e.id && s.status.emAberto)
                  .length,
            ),
        ],
      ),
      const AvisoExemplo(
        'Infraestrutura de exemplo. Confira os itens com a vistoria de cada '
        'unidade antes de usar no Censo.',
      ),
    ];
  }
}

/// Para onde a solicitação pode ir no kanban, pelo perfil: a Secretaria
/// analisa, libera verba (só o secretário), devolve ou recusa; a escola
/// reenvia o que voltou, inicia e conclui o serviço.
Set<StatusSolicitacao> destinosSolicitacao({
  required bool daRede,
  required bool secretario,
  required Solicitacao s,
}) {
  final st = s.status;
  if (daRede) {
    return {
      if (st == StatusSolicitacao.enviada) StatusSolicitacao.emAnalise,
      if (st.pendenteSecretaria) ...{
        if (secretario) StatusSolicitacao.aprovada,
        StatusSolicitacao.ajustes,
        StatusSolicitacao.recusada,
      },
    };
  }
  return switch (st) {
    StatusSolicitacao.ajustes => {StatusSolicitacao.enviada},
    StatusSolicitacao.aprovada => {StatusSolicitacao.emExecucao},
    StatusSolicitacao.emExecucao => {StatusSolicitacao.concluida},
    _ => {},
  };
}

/// Mudança de status pelo kanban, com os mesmos diálogos da tela de detalhe.
Future<void> moverSolicitacao(
  BuildContext context,
  WidgetRef ref,
  Solicitacao s,
  StatusSolicitacao para,
) async {
  final n = ref.read(solicitacoesRedeProvider.notifier);
  void avisar(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));
  switch (para) {
    case StatusSolicitacao.emAnalise:
      n.analisar(s.id);
      avisar('Marcada como em análise');
    case StatusSolicitacao.aprovada:
      await _liberarVerba(context, ref, s);
    case StatusSolicitacao.ajustes:
      final m = await _pedirTexto(
        context,
        'Devolver pra escola',
        'O que a escola precisa ajustar? *',
        obrigatorio: true,
        dica: 'Ex.: anexar mais 2 orçamentos',
      );
      if (m == null || !context.mounted) return;
      n.devolver(s.id, m);
      avisar('Devolvida pra escola');
    case StatusSolicitacao.recusada:
      final m = await _pedirTexto(
        context,
        'Recusar solicitação',
        'Motivo *',
        obrigatorio: true,
      );
      if (m == null || !context.mounted) return;
      n.recusar(s.id, m);
      avisar('Solicitação recusada');
    case StatusSolicitacao.enviada:
      final m = await _pedirTexto(
        context,
        'Reenviar à Secretaria',
        'O que foi ajustado',
      );
      if (m == null || !context.mounted) return;
      n.reenviar(s.id, m);
      avisar('Reenviada à Secretaria');
    case StatusSolicitacao.emExecucao:
      n.iniciar(s.id);
      avisar('Serviço iniciado');
    case StatusSolicitacao.concluida:
      final m = await _pedirTexto(
        context,
        'Concluir serviço',
        'Observação',
        dica: 'Ex.: nota fiscal nº 123 entregue à Secretaria',
      );
      if (m == null || !context.mounted) return;
      n.concluir(s.id, m);
      avisar('Solicitação concluída');
  }
}

/// Cartão da solicitação na lista.
class CartaoSolicitacao extends StatelessWidget {
  const CartaoSolicitacao({super.key, required this.solicitacao, this.escola});
  final Solicitacao solicitacao;
  final String? escola;

  @override
  Widget build(BuildContext context) {
    final s = solicitacao;
    final cor = corDoStatus(s.status);
    return CardGestao(
      onTap: () => context.go('/solicitacoes/${s.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                iconeCategoria(s.categoria),
                size: 18,
                color: CorGestao.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.categoria.rotulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CorGestao.textSecondary,
                  ),
                ),
              ),
              EtiquetaGestao(
                s.prioridade.rotulo,
                cor: corPrioridade(s.prioridade),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            s.titulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, height: 1.25),
          ),
          if (escola != null)
            Text(
              escola!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                color: CorGestao.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: Text(
                  s.valorLiberado != null
                      ? '${fmtReais(s.valorLiberado!)} liberados'
                      : '${fmtReais(s.custoEstimado)} estimados',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const Icon(
                Icons.attach_file_rounded,
                size: 16,
                color: CorGestao.textSecondary,
              ),
              Text(
                '${s.orcamentos.length}',
                style: const TextStyle(color: CorGestao.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              EtiquetaGestao(s.status.rotulo, cor: cor),
              const Spacer(),
              Text(
                fmtData(s.dataAbertura),
                style: const TextStyle(
                  fontSize: 12,
                  color: CorGestao.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Cartão de infraestrutura da unidade (tamanho fixo; o que falta vai pro
/// "ver mais").
class CartaoInfra extends StatelessWidget {
  const CartaoInfra({
    super.key,
    required this.escola,
    this.solicitacoesAbertas = 0,
  });
  final EscolaMunicipal escola;
  final int solicitacoesAbertas;

  static const altura = 184.0;

  @override
  Widget build(BuildContext context) {
    final e = escola;
    final cor = corDaInfra(e.infraAtendida);
    final n = solicitacoesAbertas;
    final faltando = [...e.infraFaltando]
      ..sort(
        (a, b) =>
            (itensCriticos.contains(a) ? 0 : 1) -
            (itensCriticos.contains(b) ? 0 : 1),
      );
    return CardGestao(
      onTap: () => context.go('/escolas/${e.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EtiquetaGestao(e.tipo.rotulo, cor: corDoTipo(e.tipo)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: Text(
                        e.nomeCurto,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnelProgresso(
                valor: e.infraAtendida,
                texto: fmtPct(e.infraAtendida * 100, 0),
                legenda: 'infra',
                cor: cor,
                tamanho: 58,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${e.infraEsperada.length - e.infraFaltando.length} de '
            '${e.infraEsperada.length} itens'
            '${n > 0 ? ' · $n ${n > 1 ? 'solicitações abertas' : 'solicitação aberta'}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: CorGestao.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          if (faltando.isEmpty)
            const EtiquetaGestao(
              'Infraestrutura completa',
              cor: CorGestao.success,
              icone: Icons.check_circle_rounded,
            )
          else
            EtiquetasComVerMais(
              titulo: 'Falta na unidade — ${e.nome}',
              icone: Icons.construction_rounded,
              etiquetas: [
                for (final i in faltando)
                  (
                    i.nome,
                    itensCriticos.contains(i)
                        ? CorGestao.danger
                        : CorGestao.warning,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

// ── detalhe ─────────────────────────────────────────────────────────────

/// Uma solicitação: o pedido, os orçamentos, o caminho até aqui e o que dá
/// pra fazer agora (a escola ajusta e executa; a Secretaria decide).
class SolicitacaoDetalheScreen extends ConsumerWidget {
  const SolicitacaoDetalheScreen({super.key, required this.solicitacaoId});
  final String solicitacaoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref
        .watch(solicitacoesProvider)
        .where((x) => x.id == solicitacaoId)
        .firstOrNull;
    if (s == null) {
      return PaginaGestao(
        titulo: 'Solicitação não encontrada',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Não achamos essa solicitação',
            acao: FilledButton(
              onPressed: () => context.go('/solicitacoes'),
              child: const Text('Ver solicitações'),
            ),
          ),
        ],
      );
    }
    final daRede = ref.watch(escopoEscolaProvider) == null;
    final escola = escolaPorId(ref.watch(escolasProvider), s.escolaId);
    final n = ref.read(solicitacoesRedeProvider.notifier);
    final st = s.status;
    final podeAnexar =
        !daRede && (st.pendenteSecretaria || st == StatusSolicitacao.ajustes);
    void avisar(String t) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));

    final acoes = <Widget>[
      if (daRede) ...[
        if (st == StatusSolicitacao.enviada)
          OutlinedButton.icon(
            onPressed: () {
              n.analisar(s.id);
              avisar('Marcada como em análise');
            },
            icon: const Icon(Icons.manage_search_rounded, size: 18),
            label: const Text('Analisar'),
          ),
        if (st.pendenteSecretaria &&
            ref.watch(usuarioGestaoProvider).secretarioEducacao) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: CorGestao.success),
            onPressed: () => _liberarVerba(context, ref, s),
            icon: const Icon(Icons.payments_rounded, size: 18),
            label: const Text('Liberar verba'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final m = await _pedirTexto(
                context,
                'Devolver pra escola',
                'O que a escola precisa ajustar? *',
                obrigatorio: true,
                dica: 'Ex.: anexar mais 2 orçamentos',
              );
              if (m == null) return;
              n.devolver(s.id, m);
              avisar('Devolvida pra escola');
            },
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: const Text('Devolver'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: CorGestao.danger),
            onPressed: () async {
              final m = await _pedirTexto(
                context,
                'Recusar solicitação',
                'Motivo *',
                obrigatorio: true,
              );
              if (m == null) return;
              n.recusar(s.id, m);
              avisar('Solicitação recusada');
            },
            icon: const Icon(Icons.block_rounded, size: 18),
            label: const Text('Recusar'),
          ),
        ],
      ] else ...[
        if (st == StatusSolicitacao.ajustes)
          FilledButton.icon(
            onPressed: () async {
              final m = await _pedirTexto(
                context,
                'Reenviar à Secretaria',
                'O que foi ajustado',
              );
              if (m == null) return;
              n.reenviar(s.id, m);
              avisar('Reenviada à Secretaria');
            },
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Reenviar'),
          ),
        if (st == StatusSolicitacao.aprovada)
          FilledButton.icon(
            onPressed: () {
              n.iniciar(s.id);
              avisar('Serviço iniciado');
            },
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Iniciar serviço'),
          ),
        if (st == StatusSolicitacao.emExecucao)
          FilledButton.icon(
            onPressed: () async {
              final m = await _pedirTexto(
                context,
                'Concluir serviço',
                'Observação',
                dica: 'Ex.: nota fiscal nº 123 entregue à Secretaria',
              );
              if (m == null) return;
              n.concluir(s.id, m);
              avisar('Solicitação concluída');
            },
            icon: const Icon(Icons.task_alt_rounded, size: 18),
            label: const Text('Concluir serviço'),
          ),
      ],
    ];

    final menor = s.menorOrcamento;
    final largo = ehLargo(context);
    final resumo = CardGestao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              EtiquetaGestao(s.status.rotulo, cor: corDoStatus(s.status)),
              EtiquetaGestao(
                'Prioridade ${s.prioridade.rotulo.toLowerCase()}',
                cor: corPrioridade(s.prioridade),
              ),
              EtiquetaGestao(
                s.categoria.rotulo,
                cor: CorGestao.textSecondary,
                icone: iconeCategoria(s.categoria),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(s.descricao),
          const Divider(height: 24),
          Wrap(
            spacing: 28,
            runSpacing: 12,
            children: [
              _Dado('Aberta em', fmtData(s.dataAbertura)),
              _Dado('Valor estimado', fmtReais(s.custoEstimado)),
              if (menor != null)
                _Dado('Menor orçamento', fmtReais(menor.valor)),
              if (s.valorLiberado != null)
                _Dado(
                  'Verba liberada',
                  '${fmtReais(s.valorLiberado!)} · ${s.fonte}',
                  cor: CorGestao.success,
                ),
            ],
          ),
          if (daRede && s.contaId != null) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => context.go('/financeiro?aba=pagar'),
              icon: const Icon(Icons.receipt_long_rounded, size: 18),
              label: const Text('Ver a conta a pagar no Financeiro'),
            ),
          ],
        ],
      ),
    );

    final orcamentos = CardGestao(
      titulo: 'Orçamentos',
      subtitulo: s.orcamentos.length >= 3
          ? '${s.orcamentos.length} orçamentos anexados'
          : 'Recomendado: 3 orçamentos (pesquisa de preços)',
      icone: Icons.request_quote_rounded,
      corIcone: CorGestao.laranja,
      acao: podeAnexar
          ? TextButton.icon(
              onPressed: () async {
                final o = await pedirOrcamento(context, ref);
                if (o == null) return;
                n.anexarOrcamento(s.id, o);
                avisar('Orçamento anexado');
              },
              icon: const Icon(Icons.attach_file_rounded, size: 18),
              label: const Text('Anexar'),
            )
          : null,
      child: s.orcamentos.isEmpty
          ? const Text('Nenhum orçamento anexado.')
          : Column(
              children: [
                for (final (i, o) in s.orcamentos.indexed)
                  _LinhaOrcamento(
                    orcamento: o,
                    menor: identical(o, menor) && s.orcamentos.length > 1,
                    aprovado: s.orcamentoEscolhido == i,
                  ),
              ],
            ),
    );

    final historico = CardGestao(
      titulo: 'Caminho da solicitação',
      icone: Icons.timeline_rounded,
      child: ListaComVerMais(
        children: [
          for (final (i, h) in s.historico.reversed.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0 ? CorGestao.primary : CorGestao.border,
                      ),
                    ),
                    if (i < s.historico.length - 1)
                      Container(width: 2, height: 46, color: CorGestao.border),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          h.texto,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${fmtData(h.data)} · ${h.autor}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: CorGestao.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    return PaginaGestao(
      titulo: s.titulo,
      subtitulo: escola?.nome,
      voltar: true,
      acoes: acoes,
      children: [
        if (largo)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    Entrada(child: resumo),
                    const SizedBox(height: 12),
                    Entrada(indice: 1, child: orcamentos),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: Entrada(indice: 2, child: historico)),
            ],
          )
        else ...[
          Entrada(child: resumo),
          const SizedBox(height: 12),
          Entrada(indice: 1, child: orcamentos),
          const SizedBox(height: 12),
          Entrada(indice: 2, child: historico),
        ],
      ],
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado(this.rotulo, this.valor, {this.cor});
  final String rotulo;
  final String valor;
  final Color? cor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        rotulo,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: CorGestao.textSecondary,
        ),
      ),
      Text(
        valor,
        style: TextStyle(fontWeight: FontWeight.w800, color: cor),
      ),
    ],
  );
}

class _LinhaOrcamento extends StatelessWidget {
  const _LinhaOrcamento({
    required this.orcamento,
    this.menor = false,
    this.aprovado = false,
  });
  final Orcamento orcamento;
  final bool menor;
  final bool aprovado;

  @override
  Widget build(BuildContext context) {
    final o = orcamento;
    final bytes = o.bytes;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            o.arquivo.isEmpty
                ? Icons.description_outlined
                : Icons.picture_as_pdf_rounded,
            color: CorGestao.laranja,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.fornecedor,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  [
                    if (o.documento.isNotEmpty) o.documento,
                    if (o.arquivo.isNotEmpty) o.arquivo else 'sem anexo',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CorGestao.textSecondary,
                  ),
                ),
                if (menor || aprovado) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (aprovado)
                        const EtiquetaGestao(
                          'Aprovado',
                          cor: CorGestao.success,
                          icone: Icons.check_rounded,
                        ),
                      if (menor)
                        const EtiquetaGestao(
                          'Menor preço',
                          cor: CorGestao.primary,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            fmtReais(o.valor, centavos: true),
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          if (bytes != null)
            IconButton(
              tooltip: 'Baixar ${o.arquivo}',
              onPressed: () => baixarArquivo(
                bytes,
                o.arquivo,
                o.arquivo.toLowerCase().endsWith('.pdf')
                    ? 'application/pdf'
                    : 'image/${o.arquivo.split('.').last}',
              ),
              icon: const Icon(Icons.download_rounded),
            ),
        ],
      ),
    );
  }
}

// ── diálogos ────────────────────────────────────────────────────────────

/// Texto curto (motivo, observação). Nulo se cancelou.
Future<String?> _pedirTexto(
  BuildContext context,
  String titulo,
  String rotulo, {
  bool obrigatorio = false,
  String? dica,
}) async {
  final c = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(titulo),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: c,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: rotulo, hintText: dica),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: obrigatorio && c.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, c.text.trim()),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    ),
  );
  c.dispose();
  return r;
}

/// Orçamento de um fornecedor, com o arquivo anexado. Nulo se cancelou.
Future<Orcamento?> pedirOrcamento(BuildContext context, WidgetRef ref) async {
  final fornecedor = TextEditingController();
  final documento = TextEditingController();
  final valor = TextEditingController();
  (String, Uint8List)? anexo;
  final r = await showDialog<Orcamento>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final v = lerReais(valor.text) ?? 0;
        final pronto = fornecedor.text.trim().isNotEmpty && v > 0;
        return AlertDialog(
          title: const Text('Anexar orçamento'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: fornecedor,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Fornecedor *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: documento,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [
                      MascaraNumerica(['###.###.###-##', '##.###.###/####-##']),
                    ],
                    decoration: const InputDecoration(labelText: 'CNPJ ou CPF'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valor,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Valor *',
                      prefixText: 'R\$ ',
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final a = await ref.read(escolherAnexoProvider)();
                      if (a != null) setState(() => anexo = a);
                    },
                    icon: const Icon(Icons.attach_file_rounded),
                    label: Text(
                      anexo == null
                          ? 'Anexar arquivo (PDF ou foto)'
                          : anexo!.$1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: pronto
                  ? () => Navigator.pop(
                      context,
                      Orcamento(
                        fornecedor: fornecedor.text.trim(),
                        documento: documento.text.trim(),
                        valor: v,
                        arquivo: anexo?.$1 ?? '',
                        bytes: anexo?.$2,
                      ),
                    )
                  : null,
              child: const Text('Anexar'),
            ),
          ],
        );
      },
    ),
  );
  for (final c in [fornecedor, documento, valor]) {
    c.dispose();
  }
  return r;
}

/// A Secretaria escolhe o orçamento, o valor, a fonte e o vencimento.
Future<void> _liberarVerba(
  BuildContext context,
  WidgetRef ref,
  Solicitacao s,
) async {
  final hoje = ref.read(hojeGestaoProvider);
  final menor = s.menorOrcamento;
  int? escolhido = menor == null ? null : s.orcamentos.indexOf(menor);
  final valor = TextEditingController(
    text: fmtDec(menor?.valor ?? s.custoEstimado, 2),
  );
  final vencimento = TextEditingController(
    text: fmtData(hoje.add(const Duration(days: 15))),
  );
  var fonte = fontesRecurso.firstWhere(
    (f) => f == 'PDDE',
    orElse: () => fontesRecurso.first,
  );
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final v = lerReais(valor.text) ?? 0;
        final data = lerData(vencimento.text);
        return AlertDialog(
          title: const Text('Liberar verba'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (s.orcamentos.isNotEmpty) ...[
                    DropdownButtonFormField<int?>(
                      initialValue: escolhido,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Orçamento aprovado',
                      ),
                      items: [
                        for (final (i, o) in s.orcamentos.indexed)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              '${o.fornecedor} · ${fmtReais(o.valor, centavos: true)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (i) => setState(() {
                        escolhido = i;
                        if (i != null) {
                          valor.text = fmtDec(s.orcamentos[i].valor, 2);
                        }
                      }),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: valor,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Valor liberado *',
                      prefixText: 'R\$ ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: fonte,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Fonte do recurso',
                    ),
                    items: [
                      for (final f in fontesRecurso)
                        DropdownMenuItem(value: f, child: Text(f)),
                    ],
                    onChanged: (f) => setState(() => fonte = f ?? fonte),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: vencimento,
                    onChanged: (_) => setState(() {}),
                    keyboardType: TextInputType.number,
                    inputFormatters: const [MascaraNumerica.data],
                    decoration: const InputDecoration(
                      labelText: 'Vencimento do pagamento *',
                      hintText: 'dd/mm/aaaa',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'A conta a pagar é criada no Financeiro, em nome da '
                    'unidade e do fornecedor.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: CorGestao.textSecondary,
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
              style: FilledButton.styleFrom(backgroundColor: CorGestao.success),
              onPressed: v > 0 && data != null
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const Text('Liberar'),
            ),
          ],
        );
      },
    ),
  );
  if (ok == true) {
    ref
        .read(solicitacoesRedeProvider.notifier)
        .liberarVerba(
          id: s.id,
          valor: lerReais(valor.text)!,
          fonte: fonte,
          vencimento: lerData(vencimento.text)!,
          orcamento: escolhido,
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Verba liberada. A conta a pagar está no Financeiro.',
            ),
          ),
        );
    }
  }
  valor.dispose();
  vencimento.dispose();
}

// ── nova solicitação ────────────────────────────────────────────────────

class NovaSolicitacaoScreen extends ConsumerStatefulWidget {
  const NovaSolicitacaoScreen({super.key, this.escolaId});
  final String? escolaId;

  @override
  ConsumerState<NovaSolicitacaoScreen> createState() =>
      _NovaSolicitacaoScreenState();
}

class _NovaSolicitacaoScreenState extends ConsumerState<NovaSolicitacaoScreen> {
  final _form = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _descricao = TextEditingController();
  final _valor = TextEditingController();
  late String _escola = widget.escolaId ?? ref.read(escolasProvider).first.id;
  var _categoria = CategoriaSolicitacao.manutencao;
  var _prioridade = PrioridadeSolicitacao.media;
  final _orcamentos = <Orcamento>[];

  @override
  void dispose() {
    for (final c in [_titulo, _descricao, _valor]) {
      c.dispose();
    }
    super.dispose();
  }

  void _enviar() {
    if (!_form.currentState!.validate()) return;
    final menor = _orcamentos.isEmpty
        ? null
        : _orcamentos.map((o) => o.valor).reduce((a, b) => a < b ? a : b);
    final s = ref
        .read(solicitacoesRedeProvider.notifier)
        .enviar(
          escolaId: _escola,
          categoria: _categoria,
          titulo: _titulo.text.trim(),
          descricao: _descricao.text.trim(),
          prioridade: _prioridade,
          custoEstimado: lerReais(_valor.text) ?? menor ?? 0,
          orcamentos: [..._orcamentos],
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Solicitação enviada à Secretaria')),
      );
    irSubstituindo(context, '/solicitacoes/${s.id}');
  }

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final largo = ehLargo(context);
    Widget campo(Widget w) =>
        SizedBox(width: largo ? 400 : double.infinity, child: w);
    return PaginaGestao(
      titulo: 'Nova solicitação',
      subtitulo: 'Pedido à Secretaria de Educação',
      voltar: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardGestao(
                titulo: 'O que a unidade precisa',
                icone: Icons.inbox_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in CategoriaSolicitacao.values)
                          ChoiceChip(
                            avatar: Icon(iconeCategoria(c), size: 18),
                            label: Text(c.rotulo),
                            selected: _categoria == c,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _categoria = c),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 14,
                      children: [
                        campo(
                          DropdownButtonFormField<String>(
                            initialValue: _escola,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Unidade *',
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
                            onChanged: escolas.length == 1
                                ? null
                                : (v) => setState(() => _escola = v ?? _escola),
                          ),
                        ),
                        campo(
                          DropdownButtonFormField<PrioridadeSolicitacao>(
                            initialValue: _prioridade,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Prioridade',
                            ),
                            items: [
                              for (final p
                                  in PrioridadeSolicitacao.values.reversed)
                                DropdownMenuItem(
                                  value: p,
                                  child: Text(
                                    p == PrioridadeSolicitacao.urgente
                                        ? 'Urgente (risco aos alunos)'
                                        : p.rotulo,
                                  ),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _prioridade = v ?? _prioridade),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _titulo,
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Preencha este campo'
                          : null,
                      decoration: InputDecoration(
                        labelText: 'O que precisa ser feito *',
                        hintText: _categoria.exemplo,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descricao,
                      minLines: 3,
                      maxLines: 6,
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Preencha este campo'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Detalhes *',
                        hintText:
                            'Onde fica, desde quando, risco pros alunos, '
                            'tamanho (ex.: caixa de 10 mil litros)',
                      ),
                    ),
                    const SizedBox(height: 14),
                    campo(
                      TextFormField(
                        controller: _valor,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Valor estimado',
                          prefixText: 'R\$ ',
                          helperText: 'Em branco: usa o menor orçamento',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              CardGestao(
                titulo: 'Orçamentos',
                subtitulo:
                    'Anexe o PDF ou a foto. Recomendado: 3 orçamentos '
                    '(pesquisa de preços do PDDE)',
                icone: Icons.request_quote_rounded,
                corIcone: CorGestao.laranja,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_orcamentos.isEmpty)
                      const Text(
                        'Nenhum orçamento ainda. Dá pra enviar sem e anexar '
                        'depois, se a Secretaria pedir.',
                        style: TextStyle(color: CorGestao.textSecondary),
                      ),
                    for (final (i, o) in _orcamentos.indexed)
                      Row(
                        children: [
                          Expanded(child: _LinhaOrcamento(orcamento: o)),
                          IconButton(
                            tooltip: 'Remover',
                            onPressed: () =>
                                setState(() => _orcamentos.removeAt(i)),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final o = await pedirOrcamento(context, ref);
                        if (o != null) setState(() => _orcamentos.add(o));
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Adicionar orçamento'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => voltarTela(context),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton.icon(
                    onPressed: _enviar,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Enviar à Secretaria'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
