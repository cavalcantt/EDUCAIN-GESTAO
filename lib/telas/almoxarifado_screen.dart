import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/almoxarifado_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../exportar/xlsx.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import '../widgets_kanban.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _h(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Color corNivel(NivelEstoque n) => switch (n) {
  NivelEstoque.ok => CorGestao.success,
  NivelEstoque.baixo => CorGestao.warning,
  NivelEstoque.critico => CorGestao.danger,
};

Color corSolicitacao(StatusSolicitacaoMaterial s) => switch (s) {
  StatusSolicitacaoMaterial.pendente => CorGestao.warning,
  StatusSolicitacaoMaterial.analise => CorGestao.ciano,
  StatusSolicitacaoMaterial.atendidaTotal ||
  StatusSolicitacaoMaterial.atendidaParcial => CorGestao.primary,
  StatusSolicitacaoMaterial.enviada => CorGestao.roxo,
  StatusSolicitacaoMaterial.recebida => CorGestao.success,
  StatusSolicitacaoMaterial.negada ||
  StatusSolicitacaoMaterial.cancelada => CorGestao.textSecondary,
};

/// Guia de Remessa gerada no navegador, sem guardar (1055 a 1057).
Future<void> guiaRemessa(WidgetRef ref, SolicitacaoMaterial s) async {
  final e = ref.read(almoxProvider);
  final escola = escolaPorId(ref.read(escolasRedeProvider), s.escolaId);
  final b = await gerarPdfDocumento(
    orgao: orgaoEducacao,
    unidade: 'Almoxarifado — Rua João Batistela, 715 · contato (18) 3606-8000',
    titulo: 'Guia de remessa nº ${s.numero}',
    texto:
        'Data da solicitação: ${fmtData(s.criadaEm)} · Situação: ${s.status.rotulo}\n'
        'Destinatário: ${escola?.nome ?? s.escolaId} — ${escola?.endereco ?? ''}, ${escola?.bairro ?? ''}',
    campos: [
      for (final i in s.itens)
        (
          '${e.produto(i.produtoId)?.nome ?? i.produtoId} (${e.categorias.where((c) => c.id == e.produto(i.produtoId)?.categoriaId).firstOrNull?.nome ?? ''})',
          'solicitado ${i.solicitado}${i.aprovado == null ? '' : ' · aprovado ${i.aprovado}'}${i.enviado == null ? '' : ' · enviado ${i.enviado}'} ${e.produto(i.produtoId)?.unidade ?? ''}',
        ),
    ],
    assinaturas: const ['Almoxarifado', 'Recebedor(a) na escola'],
    emitidoEm: DateTime.now(),
  );
  baixarArquivo(
    b,
    'guia-${s.numero.replaceAll('/', '-')}.pdf',
    'application/pdf',
  );
}

/// Exporta uma tabela em PDF ou Excel (999, 1015).
Future<void> exportarTabela(
  String titulo,
  List<String> colunas,
  List<List<String>> linhas, {
  required bool excel,
  String unidade = 'Almoxarifado',
}) async {
  if (excel) {
    baixarArquivo(
      gerarXlsx(
        titulo: titulo,
        subtitulo: orgaoEducacao,
        colunas: colunas,
        linhas: linhas,
      ),
      '${titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-')}.xlsx',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    return;
  }
  final b = await gerarPdfDocumento(
    orgao: orgaoEducacao,
    unidade: unidade,
    titulo: titulo,
    campos: [for (final l in linhas) (l.first, l.skip(1).join(' · '))],
    emitidoEm: DateTime.now(),
  );
  baixarArquivo(
    b,
    '${titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-')}.pdf',
    'application/pdf',
  );
}

class AlmoxarifadoScreen extends ConsumerWidget {
  const AlmoxarifadoScreen({super.key, this.aba});
  final String? aba;

  static const abasSme = [
    ('solicitacoes', 'Solicitações', Icons.inbox_outlined),
    ('central', 'Estoque central', Icons.warehouse_outlined),
    ('escolas', 'Estoque das escolas', Icons.school_outlined),
    ('catalogo', 'Catálogo', Icons.category_outlined),
    ('inteligente', 'Estoque inteligente', Icons.insights_outlined),
    ('relatorios', 'Relatórios', Icons.summarize_outlined),
    ('patrimonio', 'Patrimônio', Icons.inventory_2_outlined),
    ('config', 'Configuração', Icons.tune_rounded),
    ('auditoria', 'Auditoria', Icons.policy_outlined),
    ('avisos', 'Avisos', Icons.notifications_none_rounded),
  ];
  static const abasEscola = [
    ('minhas', 'Minhas solicitações', Icons.inbox_outlined),
    ('estoque', 'Estoque da escola', Icons.inventory_outlined),
    ('patrimonio', 'Patrimônio', Icons.inventory_2_outlined),
    ('avisos', 'Avisos', Icons.notifications_none_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final abas = u.daRede ? abasSme : abasEscola;
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Almoxarifado e patrimônio',
      subtitulo: u.daRede
          ? 'Catálogo, estoque central e atendimento às escolas'
          : 'Pedidos de material, estoque e patrimônio da unidade',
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
                        context.replace('/almoxarifado?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'central' => const _Estoque(local: central),
          'escolas' => const _EstoqueEscolas(),
          'catalogo' => const _Catalogo(),
          'inteligente' => const _Inteligente(),
          'relatorios' => const _Relatorios(),
          'patrimonio' => const _Patrimonio(),
          'config' => const _Config(),
          'auditoria' => const _Auditoria(),
          'avisos' => const _Avisos(),
          'estoque' => _Estoque(local: u.escolaId ?? central),
          _ => const _Solicitacoes(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── solicitações (987 a 993, 1002 a 1010, 1017 a 1028) ───────────────────

class _Solicitacoes extends ConsumerStatefulWidget {
  const _Solicitacoes();

  @override
  ConsumerState<_Solicitacoes> createState() => _SolicitacoesState();
}

class _SolicitacoesState extends ConsumerState<_Solicitacoes> {
  StatusSolicitacaoMaterial? _status;
  String _busca = '';
  String? _escola;
  DateTimeRange? _periodo;
  bool? _kanban;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(almoxProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final lista = [
      for (final s in e.solicitacoes)
        if ((u.daRede || s.escolaId == u.escolaId) &&
            (_status == null || s.status == _status) &&
            (_escola == null || s.escolaId == _escola) &&
            s.numero.contains(_busca) &&
            (_periodo == null ||
                (!s.criadaEm.isBefore(_periodo!.start) &&
                    !s.criadaEm.isAfter(
                      _periodo!.end.add(const Duration(days: 1)),
                    ))))
          s,
    ]..sort((a, b) => b.criadaEm.compareTo(a.criadaEm));
    final kanban = _kanban ?? MediaQuery.sizeOf(context).width >= 900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 160,
              child: TextField(
                onChanged: (v) => setState(() => _busca = v.trim()),
                decoration: const InputDecoration(hintText: 'Número'),
              ),
            ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<StatusSolicitacaoMaterial?>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos')),
                  for (final s in StatusSolicitacaoMaterial.values)
                    DropdownMenuItem(value: s, child: Text(s.rotulo)),
                ],
                onChanged: (v) => setState(() => _status = v),
              ),
            ),
            if (u.daRede)
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _escola,
                  decoration: const InputDecoration(labelText: 'Escola'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todas')),
                    for (final x in escolas)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(x.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () async {
                final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2025),
                  lastDate: DateTime(2030),
                );
                setState(() => _periodo = r);
              },
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: Text(
                _periodo == null
                    ? 'Período'
                    : '${fmtData(_periodo!.start)}–${fmtData(_periodo!.end)}',
              ),
            ),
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
            if (!u.daRede)
              FilledButton.icon(
                onPressed: () => _nova(context, u.escolaId!),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nova solicitação'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (kanban)
          QuadroKanban<SolicitacaoMaterial>(
            colunas: [
              for (final st in StatusSolicitacaoMaterial.values)
                if (_status == null || st == _status)
                  ColunaKanban(st.name, st.rotulo, corSolicitacao(st)),
            ],
            itens: lista,
            colunaDe: (s) => s.status.name,
            destinos: (s) => {for (final d in destinosMaterial(u, s)) d.name},
            aoMover: (s, d) => moverMaterial(
              context,
              ref,
              s,
              StatusSolicitacaoMaterial.values.byName(d),
            ),
            aoTocar: (s) => showDialog<void>(
              context: context,
              builder: (ctx) => Dialog(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: _CartaoSolicitacao(id: s.id),
                  ),
                ),
              ),
            ),
            cartao: (s) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.numero,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (u.daRede)
                  Text(
                    escolaPorId(escolas, s.escolaId)?.nome ?? s.escolaId,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                Text(
                  '${fmtData(s.criadaEm)} · ${s.itens.length} item(ns)',
                  style: const TextStyle(
                    fontSize: 12,
                    color: CorGestao.textSecondary,
                  ),
                ),
                if (s.comDivergencia || s.aguardandoConferencia) ...[
                  const SizedBox(height: 4),
                  EtiquetaGestao(
                    s.comDivergencia ? 'Divergência' : 'Aguardando conferência',
                    cor: s.comDivergencia
                        ? CorGestao.danger
                        : CorGestao.warning,
                  ),
                ],
              ],
            ),
          )
        else ...[
          if (lista.isEmpty)
            const VazioGestao(
              titulo: 'Nenhuma solicitação',
              icone: Icons.inbox_outlined,
            ),
          for (final s in lista) _CartaoSolicitacao(id: s.id),
        ],
      ],
    );
  }

  Future<void> _nova(BuildContext context, String escolaId) async {
    final e = ref.read(almoxProvider);
    final qtd = <String, int>{};
    final just = TextEditingController();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nova solicitação de material'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: just,
                    decoration: const InputDecoration(
                      labelText: 'Justificativa *',
                    ),
                  ),
                  for (final p in e.produtos)
                    Row(
                      children: [
                        Expanded(child: Text('${p.nome} (${p.unidade})')),
                        IconButton(
                          onPressed: (qtd[p.id] ?? 0) > 0
                              ? () => set(() => qtd[p.id] = qtd[p.id]! - 1)
                              : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        Text('${qtd[p.id] ?? 0}'),
                        IconButton(
                          onPressed: () =>
                              set(() => qtd[p.id] = (qtd[p.id] ?? 0) + 1),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  if (erro != null)
                    Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
                    ),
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
                if (just.text.trim().isEmpty) {
                  set(() => erro = 'Informe a justificativa');
                  return;
                }
                final r = ref.read(almoxProvider.notifier).solicitar(
                  escolaId,
                  just.text.trim(),
                  [
                    for (final MapEntry(key: p, value: q) in qtd.entries)
                      if (q > 0) ItemSolicitacao(produtoId: p, solicitado: q),
                  ],
                );
                if (r == null) {
                  Navigator.pop(ctx);
                  _avisar(context, 'Solicitação enviada');
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Para onde a solicitação pode ir, conforme o perfil (1017 a 1022).
Set<StatusSolicitacaoMaterial> destinosMaterial(
  UsuarioGestao u,
  SolicitacaoMaterial s,
) {
  const a = StatusSolicitacaoMaterial.analise,
      t = StatusSolicitacaoMaterial.atendidaTotal,
      p = StatusSolicitacaoMaterial.atendidaParcial,
      n = StatusSolicitacaoMaterial.negada;
  return switch (s.status) {
    StatusSolicitacaoMaterial.pendente =>
      u.daRede ? {a, t, p, n} : {StatusSolicitacaoMaterial.cancelada},
    StatusSolicitacaoMaterial.analise => u.daRede ? {t, p, n} : {},
    StatusSolicitacaoMaterial.atendidaTotal ||
    StatusSolicitacaoMaterial.atendidaParcial =>
      u.daRede ? {StatusSolicitacaoMaterial.enviada} : {},
    StatusSolicitacaoMaterial.enviada =>
      u.daRede ? {} : {StatusSolicitacaoMaterial.recebida},
    _ => {},
  };
}

/// Mudança de status pelo kanban: mesmas regras e diálogos dos botões.
Future<void> moverMaterial(
  BuildContext context,
  WidgetRef ref,
  SolicitacaoMaterial s,
  StatusSolicitacaoMaterial para,
) async {
  final n = ref.read(almoxProvider.notifier);
  void r(String? erro, String ok) => _avisar(context, erro ?? ok);
  switch (para) {
    case StatusSolicitacaoMaterial.analise:
      r(n.emAnalise(s.id), 'Em análise');
    case StatusSolicitacaoMaterial.atendidaTotal:
      r(n.atender(s.id), 'Atendida totalmente');
    case StatusSolicitacaoMaterial.atendidaParcial:
      await _parcial(context, ref, s);
    case StatusSolicitacaoMaterial.negada:
      final j = await _texto(context, 'Justificativa da recusa *');
      if (j != null && context.mounted) r(n.negar(s.id, j), 'Negada');
    case StatusSolicitacaoMaterial.enviada:
      r(n.enviar(s.id), 'Material enviado');
    case StatusSolicitacaoMaterial.cancelada:
      r(n.cancelar(s.id), 'Cancelada');
    case StatusSolicitacaoMaterial.recebida:
      final duas = ref
          .read(almoxProvider)
          .config
          .duasEtapas
          .contains(s.escolaId);
      duas && s.recebidoEm == null
          ? await _fisico(context, ref, s)
          : await _conferir(context, ref, s, duas);
    case StatusSolicitacaoMaterial.pendente:
      break;
  }
}

class _CartaoSolicitacao extends ConsumerWidget {
  const _CartaoSolicitacao({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(almoxProvider);
    final s = e.solicitacoes.firstWhere((x) => x.id == id);
    final n = ref.read(almoxProvider.notifier);
    final escola = escolaPorId(ref.watch(escolasRedeProvider), s.escolaId);
    final duas = e.config.duasEtapas.contains(s.escolaId);
    void r(String? erro, String ok) => _avisar(context, erro ?? ok);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardGestao(
        titulo:
            'Solicitação ${s.numero}${u.daRede ? ' · ${escola?.nome ?? ''}' : ''}',
        subtitulo: '${fmtData(s.criadaEm)} · ${s.justificativa}',
        icone: Icons.inventory_rounded,
        corIcone: corSolicitacao(s.status),
        acao: Wrap(
          children: [
            IconButton(
              tooltip: 'Guia de remessa (PDF)',
              onPressed: () => guiaRemessa(ref, s),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
            IconButton(
              tooltip: 'Histórico',
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Histórico ${s.numero}'),
                  content: SizedBox(
                    width: 420,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final h in s.historico)
                          Text('${_h(h.em)} · ${h.usuario} · ${h.texto}'),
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
              ),
              icon: const Icon(Icons.history_rounded),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                EtiquetaGestao(s.status.rotulo, cor: corSolicitacao(s.status)),
                if (s.comDivergencia)
                  const EtiquetaGestao(
                    'Recebido com divergência',
                    cor: CorGestao.danger,
                  ),
                if (s.aguardandoConferencia)
                  const EtiquetaGestao(
                    'Aguardando conferência',
                    cor: CorGestao.warning,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (final i in s.itens)
              Text(
                '• ${e.produto(i.produtoId)?.nome}: pedido ${i.solicitado}'
                '${i.aprovado == null ? '' : ' · aprovado ${i.aprovado}'}${i.enviado == null ? '' : ' · enviado ${i.enviado}'}${i.recebido == null ? '' : ' · recebido ${i.recebido}'}'
                '${u.daRede ? ' · saldo central ${e.saldo(central, i.produtoId)} · na escola ${e.saldo(s.escolaId, i.produtoId)}' : ''}',
              ),
            if (s.motivoRecusa.isNotEmpty) Text('Motivo: ${s.motivoRecusa}'),
            if (s.observacaoDivergencia.isNotEmpty)
              Text('Divergência: ${s.observacaoDivergencia}'),
            if (s.recebedorNome != null)
              Text(
                'Recebido por ${s.recebedorNome} em ${_h(s.recebidoEm!)}${s.conferente == null ? '' : ' · conferido por ${s.conferente}'}',
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (u.daRede && s.status == StatusSolicitacaoMaterial.pendente)
                  OutlinedButton(
                    onPressed: () => r(n.emAnalise(s.id), 'Em análise'),
                    child: const Text('Em análise'),
                  ),
                if (u.daRede &&
                    (s.status == StatusSolicitacaoMaterial.pendente ||
                        s.status == StatusSolicitacaoMaterial.analise)) ...[
                  FilledButton.tonal(
                    onPressed: () => r(n.atender(s.id), 'Atendida totalmente'),
                    child: const Text('Atender total'),
                  ),
                  OutlinedButton(
                    onPressed: () => _parcial(context, ref, s),
                    child: const Text('Atender parcial'),
                  ),
                  OutlinedButton(
                    onPressed: () async {
                      final j = await _texto(context, 'Justificativa *');
                      if (j != null) r(n.negar(s.id, j), 'Negada');
                    },
                    child: const Text('Negar'),
                  ),
                ],
                if (u.daRede &&
                    (s.status == StatusSolicitacaoMaterial.atendidaTotal ||
                        s.status == StatusSolicitacaoMaterial.atendidaParcial))
                  FilledButton(
                    onPressed: () => r(n.enviar(s.id), 'Material enviado'),
                    child: const Text('Registrar envio'),
                  ),
                if (!u.daRede && s.status == StatusSolicitacaoMaterial.pendente)
                  OutlinedButton(
                    onPressed: () => r(n.cancelar(s.id), 'Cancelada'),
                    child: const Text('Cancelar'),
                  ),
                if (!u.daRede &&
                    s.status == StatusSolicitacaoMaterial.enviada &&
                    duas &&
                    s.recebidoEm == null)
                  FilledButton.tonal(
                    onPressed: () => _fisico(context, ref, s),
                    child: const Text('1ª etapa: recebimento físico'),
                  ),
                if (!u.daRede &&
                    s.status == StatusSolicitacaoMaterial.enviada &&
                    (!duas || s.recebidoEm != null))
                  FilledButton(
                    onPressed: () => _conferir(context, ref, s, duas),
                    child: Text(
                      duas ? '2ª etapa: conferir' : 'Receber e conferir',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _parcial(
  BuildContext context,
  WidgetRef ref,
  SolicitacaoMaterial s,
) async {
  final e = ref.read(almoxProvider);
  final ap = {for (final i in s.itens) i.produtoId: i.solicitado};
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Quantidade aprovada por item'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final i in s.itens)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${e.produto(i.produtoId)?.nome} (pedido ${i.solicitado})',
                      ),
                    ),
                    IconButton(
                      onPressed: ap[i.produtoId]! > 0
                          ? () => set(
                              () => ap[i.produtoId] = ap[i.produtoId]! - 1,
                            )
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text('${ap[i.produtoId]}'),
                    IconButton(
                      onPressed: ap[i.produtoId]! < i.solicitado
                          ? () => set(
                              () => ap[i.produtoId] = ap[i.produtoId]! + 1,
                            )
                          : null,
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Aprovar'),
          ),
        ],
      ),
    ),
  );
  if (ok == true && context.mounted) {
    _avisar(
      context,
      ref.read(almoxProvider.notifier).atender(s.id, aprovados: ap) ??
          'Atendida',
    );
  }
}

Future<void> _fisico(
  BuildContext context,
  WidgetRef ref,
  SolicitacaoMaterial s,
) async {
  final nome = TextEditingController(), cpf = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Recebimento físico'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nome,
            decoration: const InputDecoration(labelText: 'Quem recebeu *'),
          ),
          TextField(
            controller: cpf,
            decoration: const InputDecoration(labelText: 'CPF *'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Não credita o estoque: falta a conferência.',
            style: TextStyle(color: CorGestao.textSecondary),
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
          child: const Text('Registrar'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    _avisar(
      context,
      ref
              .read(almoxProvider.notifier)
              .receberFisico(s.id, nome.text, cpf.text) ??
          'Recebimento físico registrado',
    );
  }
}

Future<void> _conferir(
  BuildContext context,
  WidgetRef ref,
  SolicitacaoMaterial s,
  bool duas,
) async {
  final e = ref.read(almoxProvider);
  final rec = {for (final i in s.itens) i.produtoId: i.enviado ?? 0};
  final conferente = TextEditingController(
    text: ref.read(usuarioGestaoProvider).nome,
  );
  final cpf = TextEditingController();
  final obs = TextEditingController();
  String? erro;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(
          duas ? 'Conferência dos materiais' : 'Recebimento e conferência',
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: conferente,
                  decoration: InputDecoration(
                    labelText: duas ? 'Conferente *' : 'Quem recebeu *',
                  ),
                ),
                if (!duas)
                  TextField(
                    controller: cpf,
                    decoration: const InputDecoration(labelText: 'CPF *'),
                  ),
                for (final i in s.itens)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${e.produto(i.produtoId)?.nome} (enviado ${i.enviado})',
                        ),
                      ),
                      IconButton(
                        onPressed: rec[i.produtoId]! > 0
                            ? () => set(
                                () => rec[i.produtoId] = rec[i.produtoId]! - 1,
                              )
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text('${rec[i.produtoId]}'),
                      IconButton(
                        onPressed: () =>
                            set(() => rec[i.produtoId] = rec[i.produtoId]! + 1),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                TextField(
                  controller: obs,
                  decoration: const InputDecoration(
                    labelText: 'Observação (obrigatória se houver divergência)',
                  ),
                ),
                if (erro != null)
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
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
              final r = ref
                  .read(almoxProvider.notifier)
                  .conferir(
                    s.id,
                    conferente: conferente.text.trim(),
                    recebidos: rec,
                    observacao: obs.text,
                    recebedorCpf: duas ? null : cpf.text,
                  );
              if (r == null) {
                Navigator.pop(ctx);
                _avisar(context, 'Recebido — estoque da escola creditado');
              } else {
                set(() => erro = r);
              }
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _texto(BuildContext context, String rotulo) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: rotulo),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  return ok == true ? c.text.trim() : null;
}

// ── estoque (central ou escola): 982 a 984, 1011, 1012, 1029 a 1040 ──────

class _Estoque extends ConsumerWidget {
  const _Estoque({required this.local});
  final String local;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(almoxProvider);
    final u = ref.watch(usuarioGestaoProvider);
    final movs = [
      for (final m in e.movimentos)
        if (m.local == local) m,
    ]..sort((a, b) => b.em.compareTo(a.em));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (local == central || !u.daRede)
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _movimento(context, ref, entrada: true),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Entrada'),
              ),
              OutlinedButton.icon(
                onPressed: () => _movimento(context, ref, entrada: false),
                icon: const Icon(Icons.remove_rounded, size: 18),
                label: const Text('Saída'),
              ),
            ],
          ),
        const SizedBox(height: 10),
        CardGestao(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final p in e.produtos)
                () {
                  final lotes = e.saldoPorLote(local, p.id);
                  final saldo = lotes.values.fold(0, (a, b) => a + b);
                  final nv = nivel(p, saldo);
                  return ListTile(
                    title: Text('${p.codigo} · ${p.nome}'),
                    subtitle: Text(
                      [
                        for (final MapEntry(key: l, value: v) in lotes.entries)
                          l.fim == null
                              ? '$v (sem validade)'
                              : '$v (lote ${fmtData(l.inicio!)}–${fmtData(l.fim!)})',
                      ].join(' · '),
                    ),
                    trailing: EtiquetaGestao(
                      '$saldo ${p.unidade}${nv == NivelEstoque.ok
                          ? ''
                          : nv == NivelEstoque.baixo
                          ? ' · baixo'
                          : ' · crítico'}',
                      cor: corNivel(nv),
                    ),
                  );
                }(),
            ],
          ),
        ),
        TituloSecao(
          'Movimentações',
          acao: TextButton.icon(
            onPressed: () => exportarTabela(
              'Movimentações — ${local == central ? 'estoque central' : local}',
              const ['Data', 'Produto', 'Tipo', 'Quantidade', 'Usuário'],
              [
                for (final m in movs)
                  [
                    _h(m.em),
                    e.produto(m.produtoId)?.nome ?? '',
                    m.tipo.rotulo,
                    '${m.quantidade}',
                    m.autor.nome,
                  ],
              ],
              excel: true,
            ),
            icon: const Icon(Icons.table_view_rounded, size: 18),
            label: const Text('Excel'),
          ),
        ),
        for (final m in movs.take(40))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              m.quantidade >= 0
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded,
              color: m.quantidade >= 0 ? CorGestao.success : CorGestao.danger,
            ),
            title: Text(
              '${e.produto(m.produtoId)?.nome} · ${m.quantidade > 0 ? '+' : ''}${m.quantidade}',
            ),
            subtitle: Text(
              '${m.tipo.rotulo} · ${_h(m.em)} · ${m.autor.nome}${m.estornado ? ' · ESTORNADA' : ''}${m.justificativa.isEmpty ? '' : ' · ${m.justificativa}'}',
            ),
            trailing:
                m.estornado ||
                    m.tipo == TipoMovimento.estorno ||
                    u.perfil != e.config.perfilCorrecao
                ? null
                : TextButton(
                    onPressed: () async {
                      final j = await _texto(
                        context,
                        'Justificativa da correção *',
                      );
                      if (j != null && context.mounted) {
                        _avisar(
                          context,
                          ref.read(almoxProvider.notifier).estornar(m.id, j) ??
                              'Estorno lançado',
                        );
                      }
                    },
                    child: const Text('Estornar'),
                  ),
          ),
      ],
    );
  }

  Future<void> _movimento(
    BuildContext context,
    WidgetRef ref, {
    required bool entrada,
  }) async {
    final e = ref.read(almoxProvider);
    final n = ref.read(almoxProvider.notifier);
    var p = e.produtos.first;
    final tipos = entrada
        ? (local == central
              ? const [
                  TipoMovimento.compra,
                  TipoMovimento.doacao,
                  TipoMovimento.ajusteEntrada,
                  TipoMovimento.devolucaoEscola,
                  TipoMovimento.parceria,
                ]
              : const [TipoMovimento.ajusteEntrada])
        : const [
            TipoMovimento.consumo,
            TipoMovimento.perda,
            TipoMovimento.ajusteSaida,
          ];
    var tipo = tipos.first;
    final qtd = TextEditingController(text: '1');
    DateTime? ini, fim, fab;
    Lote? loteSaida;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final lotes = e.saldoPorLote(local, p.id).keys.toList();
          Future<DateTime?> data(String t) => showDatePicker(
            context: ctx,
            helpText: t,
            firstDate: DateTime(2020),
            lastDate: DateTime(2035),
          );
          return AlertDialog(
            title: Text(entrada ? 'Entrada no estoque' : 'Saída do estoque'),
            content: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: p.id,
                    decoration: const InputDecoration(labelText: 'Produto'),
                    items: [
                      for (final x in e.produtos)
                        DropdownMenuItem(
                          value: x.id,
                          child: Text(x.nome, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => set(() {
                      p = e.produto(v!)!;
                      loteSaida = null;
                    }),
                  ),
                  DropdownButtonFormField<TipoMovimento>(
                    isExpanded: true,
                    initialValue: tipo,
                    decoration: const InputDecoration(labelText: 'Tipo'),
                    items: [
                      for (final t in tipos)
                        DropdownMenuItem(value: t, child: Text(t.rotulo)),
                    ],
                    onChanged: (v) => set(() => tipo = v ?? tipo),
                  ),
                  TextField(
                    controller: qtd,
                    decoration: InputDecoration(
                      labelText: 'Quantidade (${p.unidade})',
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (entrada && p.validade == TipoValidade.obrigatoria)
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () async {
                            final d = await data('Início da validade');
                            set(() => ini = d);
                          },
                          child: Text(
                            ini == null
                                ? 'Início da validade *'
                                : fmtData(ini!),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final d = await data('Fim da validade');
                            set(() => fim = d);
                          },
                          child: Text(
                            fim == null ? 'Fim da validade *' : fmtData(fim!),
                          ),
                        ),
                      ],
                    ),
                  if (entrada && p.validade == TipoValidade.duracaoPadrao) ...[
                    OutlinedButton(
                      onPressed: () async {
                        final d = await data('Fabricação');
                        set(() => fab = d);
                      },
                      child: Text(
                        fab == null
                            ? 'Data de fabricação *'
                            : 'Fabricação ${fmtData(fab!)}',
                      ),
                    ),
                    if (fab != null)
                      Text(
                        'Validade calculada: ${fmtData(fab!.add(Duration(days: p.duracaoDias)))} (revise antes de confirmar)',
                      ),
                  ],
                  if (entrada && p.validade == TipoValidade.indeterminada)
                    const Text(
                      'Validade indeterminada: datas não se aplicam.',
                      style: TextStyle(color: CorGestao.textSecondary),
                    ),
                  if (!entrada)
                    DropdownButtonFormField<Lote>(
                      isExpanded: true,
                      initialValue: loteSaida,
                      decoration: const InputDecoration(labelText: 'Lote *'),
                      items: [
                        for (final l in lotes)
                          DropdownMenuItem(
                            value: l,
                            child: Text(
                              l.fim == null
                                  ? 'Sem validade (${e.saldoPorLote(local, p.id)[l]})'
                                  : '${fmtData(l.inicio!)}–${fmtData(l.fim!)} (${e.saldoPorLote(local, p.id)[l]})',
                            ),
                          ),
                      ],
                      onChanged: (v) => set(() => loteSaida = v),
                    ),
                  if (erro != null)
                    Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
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
                  final q = int.tryParse(qtd.text) ?? 0;
                  String? r;
                  if (entrada) {
                    r =
                        n.loteDeEntrada(
                          p,
                          inicio: ini,
                          fim: fim,
                          fabricacao: fab,
                        ) ??
                        n.movimentar(
                          local: local,
                          produtoId: p.id,
                          quantidade: q,
                          tipo: tipo,
                          lote: n.lotePara(
                            p,
                            inicio: ini,
                            fim: fim,
                            fabricacao: fab,
                          ),
                        );
                  } else {
                    r = loteSaida == null
                        ? 'Escolha o lote'
                        : n.movimentar(
                            local: local,
                            produtoId: p.id,
                            quantidade: q,
                            tipo: tipo,
                            lote: loteSaida!,
                          );
                  }
                  if (r == null) {
                    Navigator.pop(ctx);
                  } else {
                    set(() => erro = r);
                  }
                },
                child: const Text('Confirmar'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── estoque das escolas e transferência (985, 986) ───────────────────────

class _EstoqueEscolas extends ConsumerStatefulWidget {
  const _EstoqueEscolas();

  @override
  ConsumerState<_EstoqueEscolas> createState() => _EstoqueEscolasState();
}

class _EstoqueEscolasState extends ConsumerState<_EstoqueEscolas> {
  String _escola = 'esc-01';

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasRedeProvider);
    final e = ref.watch(almoxProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _escola,
                decoration: const InputDecoration(labelText: 'Escola'),
                items: [
                  for (final x in escolas)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(x.nome, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _escola = v ?? _escola),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                var para = escolas.firstWhere((x) => x.id != _escola).id;
                var prod = e.produtos.first.id;
                final q = TextEditingController(text: '1');
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => StatefulBuilder(
                    builder: (ctx, set) => AlertDialog(
                      title: const Text('Transferir para outra escola'),
                      content: SizedBox(
                        width: 420,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: prod,
                              decoration: const InputDecoration(
                                labelText: 'Produto',
                              ),
                              items: [
                                for (final p in e.produtos)
                                  DropdownMenuItem(
                                    value: p.id,
                                    child: Text(
                                      '${p.nome} (${e.saldo(_escola, p.id)})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => set(() => prod = v ?? prod),
                            ),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: para,
                              decoration: const InputDecoration(
                                labelText: 'Destino',
                              ),
                              items: [
                                for (final x in escolas)
                                  if (x.id != _escola)
                                    DropdownMenuItem(
                                      value: x.id,
                                      child: Text(
                                        x.nome,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                              ],
                              onChanged: (v) => set(() => para = v ?? para),
                            ),
                            TextField(
                              controller: q,
                              decoration: const InputDecoration(
                                labelText: 'Quantidade',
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
                          child: const Text('Transferir'),
                        ),
                      ],
                    ),
                  ),
                );
                if (ok == true && context.mounted) {
                  _avisar(
                    context,
                    ref
                            .read(almoxProvider.notifier)
                            .transferir(
                              _escola,
                              para,
                              prod,
                              int.tryParse(q.text) ?? 0,
                            ) ??
                        'Transferido',
                  );
                }
              },
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('Transferir'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Estoque(local: _escola),
      ],
    );
  }
}

// ── catálogo (979 a 982) ─────────────────────────────────────────────────

class _Catalogo extends ConsumerWidget {
  const _Catalogo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(almoxProvider);
    final n = ref.read(almoxProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSecao(
          'Categorias',
          acao: TextButton.icon(
            onPressed: () async {
              final t = await _texto(context, 'Nome da categoria *');
              if (t != null && t.isNotEmpty) {
                n.salvarCategoria(
                  CategoriaProduto(
                    'c-${DateTime.now().microsecondsSinceEpoch}',
                    t,
                  ),
                );
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Categoria'),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in e.categorias)
              InputChip(
                label: Text(
                  '${c.nome} (${e.produtos.where((p) => p.categoriaId == c.id).length})',
                ),
                onDeleted: () => _avisar(
                  context,
                  n.excluirCategoria(c.id) ?? 'Categoria excluída',
                ),
              ),
          ],
        ),
        TituloSecao(
          'Produtos',
          acao: TextButton.icon(
            onPressed: () => _produto(context, ref, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Produto'),
          ),
        ),
        for (final p in e.produtos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${p.codigo} · ${p.nome}'),
            subtitle: Text(
              '${e.categorias.where((c) => c.id == p.categoriaId).firstOrNull?.nome ?? ''} · ${p.unidade} · validade ${switch (p.validade) {
                TipoValidade.obrigatoria => 'obrigatória',
                TipoValidade.indeterminada => 'indeterminada',
                TipoValidade.duracaoPadrao => '${p.duracaoDias} dias da fabricação',
              }} · mínimo ${p.minimo} · crítico ${p.critico}',
            ),
            trailing: IconButton(
              tooltip: 'Editar',
              onPressed: () => _produto(context, ref, p),
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
      ],
    );
  }

  Future<void> _produto(BuildContext context, WidgetRef ref, Produto? p) async {
    final e = ref.read(almoxProvider);
    final c = {
      'codigo': TextEditingController(text: p?.codigo ?? e.proximoCodigo()),
      'nome': TextEditingController(text: p?.nome),
      'unidade': TextEditingController(text: p?.unidade ?? 'unidade'),
      'min': TextEditingController(text: '${p?.minimo ?? 10}'),
      'crit': TextEditingController(text: '${p?.critico ?? 4}'),
      'dur': TextEditingController(text: '${p?.duracaoDias ?? 365}'),
      'valor': TextEditingController(text: '${p?.valorUnitario ?? 0}'),
    };
    var cat = p?.categoriaId ?? e.categorias.first.id;
    var val = p?.validade ?? TipoValidade.indeterminada;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(p == null ? 'Novo produto' : 'Editar produto'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: c['codigo'],
                    decoration: const InputDecoration(
                      labelText: 'Código (sugerido)',
                    ),
                  ),
                  TextField(
                    controller: c['nome'],
                    decoration: const InputDecoration(labelText: 'Nome *'),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: cat,
                    decoration: const InputDecoration(labelText: 'Categoria'),
                    items: [
                      for (final x in e.categorias)
                        DropdownMenuItem(value: x.id, child: Text(x.nome)),
                    ],
                    onChanged: (v) => set(() => cat = v ?? cat),
                  ),
                  TextField(
                    controller: c['unidade'],
                    decoration: const InputDecoration(
                      labelText: 'Unidade de medida',
                    ),
                  ),
                  DropdownButtonFormField<TipoValidade>(
                    isExpanded: true,
                    initialValue: val,
                    decoration: const InputDecoration(labelText: 'Validade'),
                    items: const [
                      DropdownMenuItem(
                        value: TipoValidade.obrigatoria,
                        child: Text('Obrigatória'),
                      ),
                      DropdownMenuItem(
                        value: TipoValidade.indeterminada,
                        child: Text('Indeterminada'),
                      ),
                      DropdownMenuItem(
                        value: TipoValidade.duracaoPadrao,
                        child: Text('Duração padrão desde a fabricação'),
                      ),
                    ],
                    onChanged: (v) => set(() => val = v ?? val),
                  ),
                  if (val == TipoValidade.duracaoPadrao)
                    TextField(
                      controller: c['dur'],
                      decoration: const InputDecoration(
                        labelText: 'Duração (dias)',
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: c['min'],
                          decoration: const InputDecoration(
                            labelText: 'Estoque mínimo',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: c['crit'],
                          decoration: const InputDecoration(
                            labelText: 'Estoque crítico',
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: c['valor'],
                    decoration: const InputDecoration(
                      labelText: 'Valor unitário (R\$)',
                    ),
                  ),
                  if (erro != null)
                    Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
                    ),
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
                if (c['nome']!.text.trim().isEmpty) {
                  set(() => erro = 'Informe o nome');
                  return;
                }
                final r = ref
                    .read(almoxProvider.notifier)
                    .salvarProduto(
                      Produto(
                        id:
                            p?.id ??
                            'p-${DateTime.now().microsecondsSinceEpoch}',
                        codigo: c['codigo']!.text.trim(),
                        nome: c['nome']!.text.trim(),
                        categoriaId: cat,
                        unidade: c['unidade']!.text.trim(),
                        validade: val,
                        duracaoDias: int.tryParse(c['dur']!.text) ?? 0,
                        minimo: int.tryParse(c['min']!.text) ?? 0,
                        critico: int.tryParse(c['crit']!.text) ?? 0,
                        valorUnitario:
                            double.tryParse(
                              c['valor']!.text.replaceAll(',', '.'),
                            ) ??
                            0,
                      ),
                    );
                if (r == null) {
                  Navigator.pop(ctx);
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── estoque inteligente (1044 a 1054) ────────────────────────────────────

class _Inteligente extends ConsumerWidget {
  const _Inteligente();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(almoxProvider);
    final n = ref.read(almoxProvider.notifier);
    if (!e.config.estoqueInteligente) {
      return VazioGestao(
        titulo: 'Estoque inteligente desligado',
        texto: 'Vale o controle tradicional de mínimo e crítico. Ligue em Configuração.',
        icone: Icons.insights_outlined,
        acao: FilledButton(
          onPressed: () =>
              n.configurar(e.config.copiar(estoqueInteligente: true)),
          child: const Text('Ligar'),
        ),
      );
    }
    final ia = analisar(e, ref.watch(hojeGestaoProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _avisar(
              context,
              '${n.gerarSugestoes()} sugestão(ões) de compra',
            ),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Gerar sugestões de compra'),
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Produto')),
                DataColumn(label: Text('Curva')),
                DataColumn(label: Text('Consumo/dia'), numeric: true),
                DataColumn(label: Text('Segurança'), numeric: true),
                DataColumn(label: Text('Ponto de pedido'), numeric: true),
                DataColumn(label: Text('Saldo'), numeric: true),
                DataColumn(label: Text('Dias restantes'), numeric: true),
                DataColumn(label: Text('Alerta')),
              ],
              rows: [
                for (final p in e.produtos)
                  () {
                    final x = ia[p.id]!;
                    final saldo = e.saldo(central, p.id);
                    final alerta =
                        x.pontoPedido > 0 && saldo < x.pontoPedido * .5
                        ? 'Crítico'
                        : x.pontoPedido > 0 && saldo <= x.pontoPedido
                        ? 'Ponto de pedido'
                        : '—';
                    return DataRow(
                      cells: [
                        DataCell(Text(p.nome)),
                        DataCell(Text(x.classe)),
                        DataCell(Text(fmtDec(x.consumoDia))),
                        DataCell(Text(fmtDec(x.seguranca))),
                        DataCell(Text(fmtDec(x.pontoPedido))),
                        DataCell(Text('$saldo')),
                        DataCell(
                          Text(
                            x.diasRestantes == null
                                ? '—'
                                : fmtDec(x.diasRestantes!, 0),
                          ),
                        ),
                        DataCell(
                          Text(
                            alerta,
                            style: TextStyle(
                              color: alerta == 'Crítico'
                                  ? CorGestao.danger
                                  : alerta == 'Ponto de pedido'
                                  ? CorGestao.warning
                                  : null,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    );
                  }(),
              ],
            ),
          ),
        ),
        const TituloSecao('Sugestões de compra'),
        for (final s in e.sugestoes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${e.produto(s.produtoId)?.nome}: ${s.quantidade} ${e.produto(s.produtoId)?.unidade}',
            ),
            subtitle: Text(
              '${s.status.name}${s.justificativa.isEmpty ? '' : ' · ${s.justificativa}'}',
            ),
            trailing: s.status != StatusSugestao.pendente
                ? (s.status == StatusSugestao.aprovada
                      ? TextButton(
                          onPressed: () =>
                              n.decidirSugestao(s.id, StatusSugestao.executada),
                          child: const Text('Executada'),
                        )
                      : null)
                : Wrap(
                    children: [
                      TextButton(
                        onPressed: () =>
                            n.decidirSugestao(s.id, StatusSugestao.aprovada),
                        child: const Text('Aprovar'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final j = await _texto(context, 'Justificativa *');
                          if (j != null && context.mounted) {
                            _avisar(
                              context,
                              n.decidirSugestao(
                                    s.id,
                                    StatusSugestao.rejeitada,
                                    justificativa: j,
                                  ) ??
                                  'Rejeitada',
                            );
                          }
                        },
                        child: const Text('Rejeitar'),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }
}

// ── relatórios (995 a 999, 1013 a 1015) ──────────────────────────────────

class _Relatorios extends ConsumerWidget {
  const _Relatorios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(almoxProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final locais = {central, for (final m in e.movimentos) m.local};
    final consolidado = [
      for (final p in e.produtos)
        [p.nome, for (final l in locais) '${e.saldo(l, p.id)}'],
    ];
    final consumo = [
      for (final p in e.produtos)
        [
          p.nome,
          '${-e.movimentos.where((m) => m.produtoId == p.id && m.valeParaCalculo && m.quantidade < 0).fold(0, (s, m) => s + m.quantidade)}',
        ],
    ];
    final pedidos = <String, int>{};
    for (final s in e.solicitacoes) {
      for (final i in s.itens) {
        pedidos.update(
          i.produtoId,
          (v) => v + i.solicitado,
          ifAbsent: () => i.solicitado,
        );
      }
    }
    final ranking = [
      for (final p in e.produtos) [p.nome, '${pedidos[p.id] ?? 0}'],
    ]..sort((a, b) => int.parse(b[1]).compareTo(int.parse(a[1])));
    final diverg = [
      for (final s in e.solicitacoes)
        if (s.comDivergencia)
          [
            s.numero,
            escolaPorId(escolas, s.escolaId)?.nome ?? '',
            s.observacaoDivergencia,
          ],
    ];
    Widget rel(String titulo, List<String> cols, List<List<String>> linhas) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CardGestao(
            titulo: titulo,
            subtitulo: '${linhas.length} linha(s)',
            acao: Wrap(
              children: [
                TextButton(
                  onPressed: () =>
                      exportarTabela(titulo, cols, linhas, excel: false),
                  child: const Text('PDF'),
                ),
                TextButton(
                  onPressed: () =>
                      exportarTabela(titulo, cols, linhas, excel: true),
                  child: const Text('Excel'),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final l in linhas.take(6)) Text(l.join(' · '))],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rel('Estoque consolidado (central e escolas)', [
          'Produto',
          for (final l in locais)
            l == central ? 'Central' : escolaPorId(escolas, l)?.nome ?? l,
        ], consolidado),
        rel('Consumo por produto', const [
          'Produto',
          'Saídas no período',
        ], consumo),
        rel('Produtos mais e menos solicitados', const [
          'Produto',
          'Quantidade pedida',
        ], ranking),
        rel('Solicitações com divergência de recebimento', const [
          'Número',
          'Escola',
          'Observação',
        ], diverg),
      ],
    );
  }
}

// ── patrimônio (1066 a 1071) ─────────────────────────────────────────────

class _Patrimonio extends ConsumerStatefulWidget {
  const _Patrimonio();

  @override
  ConsumerState<_Patrimonio> createState() => _PatrimonioState();
}

class _PatrimonioState extends ConsumerState<_Patrimonio> {
  late int _ano = ref.read(hojeGestaoProvider).year;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(almoxProvider);
    final n = ref.read(almoxProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    final meu = u.escolaId;
    String nomeLocal(String l) => l == 'sede'
        ? 'Sede do Departamento'
        : escolaPorId(escolas, l)?.nome ?? l;
    final meus = [
      for (final b in e.bens)
        if ((meu == null || b.local == meu) && b.anoAquisicao <= _ano) b,
    ];
    final disponiveis = [
      for (final b in e.bens)
        if (b.situacao == SituacaoBem.disponibilizado && b.local != meu) b,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (
              var a = ref.watch(hojeGestaoProvider).year - 2;
              a <= ref.watch(hojeGestaoProvider).year;
              a++
            )
              ChoiceChip(
                label: Text('$a'),
                selected: a == _ano,
                onSelected: (_) => setState(() => _ano = a),
              ),
            FilledButton.icon(
              onPressed: () => _novo(context, meu ?? 'sede'),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Cadastrar bem'),
            ),
            OutlinedButton.icon(
              onPressed: () => exportarTabela(
                'Patrimônio por unidade',
                const [
                  'Número',
                  'Tipo',
                  'Modelo',
                  'Local',
                  'Origem',
                  'Situação',
                ],
                [
                  for (final b in meus)
                    [
                      b.numero,
                      b.tipo,
                      b.modelo,
                      nomeLocal(b.local),
                      b.origem,
                      b.situacao.name,
                    ],
                ],
                excel: false,
              ),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Relação de patrimônio'),
            ),
          ],
        ),
        TituloSecao(
          meu == null ? 'Patrimônio da rede' : 'Patrimônio da unidade',
        ),
        for (final b in meus)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(switch (b.situacao) {
              SituacaoBem.emUso => Icons.check_circle_outline,
              SituacaoBem.disponibilizado => Icons.volunteer_activism_outlined,
              SituacaoBem.reservado => Icons.bookmark_added_outlined,
              _ => Icons.delete_outline,
            }),
            title: Text('${b.numero} · ${b.tipo} · ${b.modelo}'),
            subtitle: Text(
              '${nomeLocal(b.local)} · ${b.origem} · ${switch (b.situacao) {
                SituacaoBem.emUso => 'em uso',
                SituacaoBem.inservivelSolicitado => 'inservível — baixa solicitada',
                SituacaoBem.inservivelBaixado => 'inservível — baixado',
                SituacaoBem.disponibilizado => 'disponibilizado à rede',
                SituacaoBem.reservado => 'reservado para ${nomeLocal(b.reservadoPara ?? '')}',
              }}${b.imagens.isEmpty ? '' : ' · ${b.imagens.length} foto(s)'}',
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'inservivel') {
                  final fs = await FilePicker.pickFiles(
                    type: FileType.image,
                    dialogTitle: 'Fotos que comprovam o estado',
                  );
                  n.salvarBem(
                    b.copiar(
                      situacao: SituacaoBem.inservivelSolicitado,
                      imagens: [
                        ...b.imagens,
                        for (final f in fs) await f.readAsBytes(),
                      ],
                    ),
                  );
                }
                if (v == 'baixar') {
                  n.salvarBem(
                    b.copiar(situacao: SituacaoBem.inservivelBaixado),
                  );
                }
                if (v == 'disponibilizar') {
                  n.salvarBem(b.copiar(situacao: SituacaoBem.disponibilizado));
                }
                if (v == 'transferir' && b.reservadoPara != null) {
                  n.salvarBem(
                    b.copiar(
                      local: b.reservadoPara,
                      situacao: SituacaoBem.emUso,
                      limparReserva: true,
                    ),
                  );
                }
              },
              itemBuilder: (_) => [
                if (b.situacao == SituacaoBem.emUso)
                  const PopupMenuItem(
                    value: 'inservivel',
                    child: Text('Declarar inservível (com fotos)'),
                  ),
                if (b.situacao == SituacaoBem.emUso)
                  const PopupMenuItem(
                    value: 'disponibilizar',
                    child: Text('Disponibilizar para outras unidades'),
                  ),
                if (u.daRede && b.situacao == SituacaoBem.inservivelSolicitado)
                  const PopupMenuItem(
                    value: 'baixar',
                    child: Text('Aprovar baixa'),
                  ),
                if (u.daRede && b.situacao == SituacaoBem.reservado)
                  const PopupMenuItem(
                    value: 'transferir',
                    child: Text('Concluir transferência'),
                  ),
              ],
            ),
          ),
        TituloSecao(
          'Disponibilizados por outras unidades (${disponiveis.length})',
        ),
        for (final b in disponiveis)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${b.numero} · ${b.tipo} · ${b.modelo}'),
            subtitle: Text('${nomeLocal(b.local)} · ${b.descricao}'),
            trailing: meu == null
                ? null
                : TextButton(
                    onPressed: () => _avisar(
                      context,
                      n.reservarBem(b.numero, meu) ?? 'Reserva solicitada',
                    ),
                    child: const Text('Reservar'),
                  ),
          ),
      ],
    );
  }

  Future<void> _novo(BuildContext context, String local) async {
    final c = {
      for (final k in ['numero', 'tipo', 'origem', 'modelo', 'descricao'])
        k: TextEditingController(),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cadastrar bem patrimonial'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: c['numero'],
                decoration: const InputDecoration(
                  labelText: 'Número do patrimônio *',
                ),
              ),
              TextField(
                controller: c['tipo'],
                decoration: const InputDecoration(labelText: 'Tipo *'),
              ),
              TextField(
                controller: c['origem'],
                decoration: const InputDecoration(
                  labelText: 'Origem (compra, FNDE, PDDE, doação…) *',
                ),
              ),
              TextField(
                controller: c['modelo'],
                decoration: const InputDecoration(labelText: 'Modelo *'),
              ),
              TextField(
                controller: c['descricao'],
                decoration: const InputDecoration(labelText: 'Descrição'),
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
    );
    if (ok != true || c.values.take(4).any((x) => x.text.trim().isEmpty)) {
      return;
    }
    ref
        .read(almoxProvider.notifier)
        .salvarBem(
          BemPatrimonio(
            numero: c['numero']!.text.trim(),
            tipo: c['tipo']!.text.trim(),
            local: local,
            origem: c['origem']!.text.trim(),
            modelo: c['modelo']!.text.trim(),
            descricao: c['descricao']!.text.trim(),
            anoAquisicao: ref.read(hojeGestaoProvider).year,
          ),
        );
  }
}

// ── configuração, auditoria, avisos (994, 1043, 1058 a 1065) ─────────────

class _Config extends ConsumerWidget {
  const _Config();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(almoxProvider).config;
    final n = ref.read(almoxProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Usar estoque central'),
          value: c.usaEstoqueCentral,
          onChanged: (v) => n.configurar(c.copiar(usaEstoqueCentral: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Estoque inteligente'),
          value: c.estoqueInteligente,
          onChanged: (v) => n.configurar(c.copiar(estoqueInteligente: v)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Período de solicitações'),
          subtitle: Text(
            c.periodoInicio == null
                ? 'Sempre aberto'
                : '${fmtData(c.periodoInicio!)} a ${fmtData(c.periodoFim!)}',
          ),
          trailing: Wrap(
            children: [
              TextButton(
                onPressed: () async {
                  final r = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2025),
                    lastDate: DateTime(2030),
                  );
                  if (r != null) {
                    n.configurar(
                      c.copiar(periodoInicio: r.start, periodoFim: r.end),
                    );
                  }
                },
                child: const Text('Definir'),
              ),
              TextButton(
                onPressed: () => n.configurar(c.copiar(limparPeriodo: true)),
                child: const Text('Sempre aberto'),
              ),
            ],
          ),
        ),
        Row(
          children: [
            const Expanded(
              child: Text('Janela de correção de movimentação (dias)'),
            ),
            IconButton(
              onPressed: () => n.configurar(
                c.copiar(
                  janelaCorrecaoDias: (c.janelaCorrecaoDias - 1).clamp(1, 365),
                ),
              ),
              icon: const Icon(Icons.remove_rounded),
            ),
            Text('${c.janelaCorrecaoDias}'),
            IconButton(
              onPressed: () => n.configurar(
                c.copiar(janelaCorrecaoDias: c.janelaCorrecaoDias + 1),
              ),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        Row(
          children: [
            const Expanded(child: Text('Prazo de atendimento (dias)')),
            IconButton(
              onPressed: () => n.configurar(
                c.copiar(
                  prazoAtendimentoDias: (c.prazoAtendimentoDias - 1).clamp(
                    1,
                    90,
                  ),
                ),
              ),
              icon: const Icon(Icons.remove_rounded),
            ),
            Text('${c.prazoAtendimentoDias}'),
            IconButton(
              onPressed: () => n.configurar(
                c.copiar(prazoAtendimentoDias: c.prazoAtendimentoDias + 1),
              ),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        DropdownButtonFormField<PerfilAcesso>(
          isExpanded: true,
          initialValue: c.perfilCorrecao,
          decoration: const InputDecoration(
            labelText: 'Perfil autorizado a corrigir movimentações',
          ),
          items: [
            for (final p in PerfilAcesso.values)
              DropdownMenuItem(value: p, child: Text(p.rotulo)),
          ],
          onChanged: (v) => n.configurar(c.copiar(perfilCorrecao: v)),
        ),
        const TituloSecao('Escolas com recebimento em duas etapas'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final x in escolas)
              FilterChip(
                label: Text(x.nome, overflow: TextOverflow.ellipsis),
                selected: c.duasEtapas.contains(x.id),
                onSelected: (v) => n.configurar(
                  c.copiar(
                    duasEtapas: v
                        ? {...c.duasEtapas, x.id}
                        : {
                            for (final y in c.duasEtapas)
                              if (y != x.id) y,
                          },
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Auditoria extends ConsumerWidget {
  const _Auditoria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(almoxProvider).auditoria;
    if (a.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhuma operação registrada ainda',
        icone: Icons.policy_outlined,
      );
    }
    return Column(
      children: [
        for (final x in a.reversed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${x.tabela} · ${x.acao} · ${x.autor.nome} (${x.autor.cpf})',
            ),
            subtitle: Text(
              '${_h(x.em)} · IP ${x.autor.ip} · ${x.antes.isEmpty ? '' : 'antes: ${x.antes} · '}${x.depois.isEmpty ? '' : 'depois: ${x.depois}'}${x.justificativa.isEmpty ? '' : ' · ${x.justificativa}'}',
            ),
          ),
      ],
    );
  }
}

class _Avisos extends ConsumerWidget {
  const _Avisos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final para = u.daRede ? 'sme' : u.escolaId;
    final l = [
      for (final x in ref.watch(almoxProvider).avisos)
        if (x.para == para) x,
    ].reversed.toList();
    if (l.isEmpty) {
      return const VazioGestao(
        titulo: 'Sem avisos',
        icone: Icons.notifications_none_rounded,
      );
    }
    return Column(
      children: [
        for (final x in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(x.texto),
            subtitle: Text(_h(x.em)),
          ),
      ],
    );
  }
}
