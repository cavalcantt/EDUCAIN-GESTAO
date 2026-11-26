import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/servicos_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

const _mesesCurto = [
  'Jan',
  'Fev',
  'Mar',
  'Abr',
  'Mai',
  'Jun',
  'Jul',
  'Ago',
  'Set',
  'Out',
  'Nov',
  'Dez',
];

/// Consumos (867 a 875) e suporte de TI (1208 a 1220).
class ServicosScreen extends ConsumerStatefulWidget {
  const ServicosScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<ServicosScreen> createState() => _ServicosState();
}

class _ServicosState extends ConsumerState<ServicosScreen> {
  String? _escola;
  late int _ano = ref.read(hojeGestaoProvider).year;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final esc = u.escolaId ?? _escola ?? 'esc-01';
    final abas = const [
      ('consumos', 'Telefone, energia e água', Icons.bolt_outlined),
      ('ti', 'Suporte de TI', Icons.computer_outlined),
    ];
    final atual = abas.indexWhere((x) => x.$1 == widget.aba).clamp(0, 1);
    return PaginaGestao(
      titulo: 'Serviços da unidade',
      subtitulo: 'Consumos mensais e ordens de serviço de informática',
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (i, x) in abas.indexed)
              ChoiceChip(
                avatar: Icon(x.$3, size: 18),
                label: Text(x.$2),
                selected: i == atual,
                onSelected: (_) => context.replace('/servicos?aba=${x.$1}'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (u.daRede)
              SizedBox(
                width: 300,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: esc,
                  decoration: const InputDecoration(labelText: 'Unidade'),
                  items: [
                    for (final x in escolas)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(x.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _ano,
                decoration: const InputDecoration(labelText: 'Ano'),
                items: [
                  for (
                    var a = DateTime.now().year - 1;
                    a <= DateTime.now().year;
                    a++
                  )
                    DropdownMenuItem(value: a, child: Text('$a')),
                ],
                onChanged: (v) => setState(() => _ano = v ?? _ano),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (atual == 0)
          _Consumos(escolaId: esc, ano: _ano)
        else
          _Ti(escolaId: u.daRede ? null : esc, ano: _ano),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Consumos extends ConsumerWidget {
  const _Consumos({required this.escolaId, required this.ano});
  final String escolaId;
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(consumoProvider);
    final n = ref.read(consumoProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tipo in TipoConsumo.values)
          () {
            final pontos = [
              for (final p in e.pontos)
                if (p.escolaId == escolaId && p.tipo == tipo) p,
            ];
            final porMes = [
              for (var m = 1; m <= 12; m++)
                pontos.fold(0.0, (s, p) => s + e.valor(p.id, ano, m)),
            ];
            final total = porMes.fold(0.0, (a, b) => a + b);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CardGestao(
                titulo: tipo.rotulo,
                subtitulo:
                    '${pontos.length} ${tipo.identificador.toLowerCase()}(s) · ${fmtReais(total)} no ano',
                icone: switch (tipo) {
                  TipoConsumo.telefone => Icons.phone_rounded,
                  TipoConsumo.energia => Icons.bolt_rounded,
                  TipoConsumo.agua => Icons.water_drop_rounded,
                },
                acao: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Cadastrar',
                      onPressed: () async {
                        final c = TextEditingController(),
                            d = TextEditingController();
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Novo: ${tipo.identificador}'),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextField(
                                  controller: c,
                                  decoration: InputDecoration(
                                    labelText: '${tipo.identificador} *',
                                  ),
                                ),
                                TextField(
                                  controller: d,
                                  decoration: const InputDecoration(
                                    labelText: 'Descrição',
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
                        if (ok == true && context.mounted) {
                          _avisar(
                            context,
                            n.cadastrar(
                                  PontoConsumo(
                                    id: '${tipo.name}-${DateTime.now().microsecondsSinceEpoch}',
                                    escolaId: escolaId,
                                    tipo: tipo,
                                    codigo: c.text.trim(),
                                    descricao: d.text.trim(),
                                  ),
                                ) ??
                                'Cadastrado',
                          );
                        }
                      },
                      icon: const Icon(Icons.add_rounded),
                    ),
                    TextButton(
                      onPressed: () => exportarTabela(
                        'Custos mensais — ${tipo.rotulo} $ano',
                        [tipo.identificador, ..._mesesCurto, 'Total'],
                        [
                          for (final p in pontos)
                            [
                              p.codigo,
                              for (var m = 1; m <= 12; m++)
                                fmtReais(e.valor(p.id, ano, m)),
                              fmtReais(
                                [
                                  for (var m = 1; m <= 12; m++)
                                    e.valor(p.id, ano, m),
                                ].fold(0.0, (a, b) => a + b),
                              ),
                            ],
                        ],
                        excel: false,
                        unidade: 'Serviços da unidade',
                      ),
                      child: const Text('Relatório'),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BarrasHorizontais(
                      itens: [
                        for (var m = 1; m <= 12; m++)
                          if (porMes[m - 1] > 0)
                            ItemBarra(
                              _mesesCurto[m - 1],
                              porMes[m - 1],
                              texto: fmtReais(porMes[m - 1]),
                            ),
                      ],
                    ),
                    for (final p in pontos)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${p.codigo}${p.descricao.isEmpty ? '' : ' · ${p.descricao}'}',
                        ),
                        trailing: TextButton(
                          onPressed: () async {
                            var mes = DateTime.now().month;
                            final v = TextEditingController();
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => StatefulBuilder(
                                builder: (ctx, set) => AlertDialog(
                                  title: Text('Fatura — ${p.codigo}'),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      DropdownButtonFormField<int>(
                                        isExpanded: true,
                                        initialValue: mes,
                                        decoration: const InputDecoration(
                                          labelText: 'Mês',
                                        ),
                                        items: [
                                          for (var m = 1; m <= 12; m++)
                                            DropdownMenuItem(
                                              value: m,
                                              child: Text(_mesesCurto[m - 1]),
                                            ),
                                        ],
                                        onChanged: (x) =>
                                            set(() => mes = x ?? mes),
                                      ),
                                      TextField(
                                        controller: v,
                                        decoration: const InputDecoration(
                                          labelText: 'Valor (R\$)',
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
                                      child: const Text('Lançar'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                            if (ok == true && context.mounted) {
                              _avisar(
                                context,
                                n.lancar(
                                      p.id,
                                      ano,
                                      mes,
                                      double.tryParse(
                                            v.text
                                                .replaceAll('.', '')
                                                .replaceAll(',', '.'),
                                          ) ??
                                          -1,
                                    ) ??
                                    'Fatura lançada',
                              );
                            }
                          },
                          child: const Text('Lançar fatura'),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }
}

class _Ti extends ConsumerStatefulWidget {
  const _Ti({this.escolaId, required this.ano});
  final String? escolaId;
  final int ano;

  @override
  ConsumerState<_Ti> createState() => _TiState();
}

class _TiState extends ConsumerState<_Ti> {
  StatusOs? _status;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final l = [
      for (final o in ref.watch(osProvider))
        if ((widget.escolaId == null || o.escolaId == widget.escolaId) &&
            (_status == null || o.status == _status) &&
            o.criadaEm.year == widget.ano)
          o,
    ]..sort((a, b) => b.criadaEm.compareTo(a.criadaEm));
    final escolas = ref.watch(escolasRedeProvider);
    final n = ref.read(osProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () async {
                final d = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Nova solicitação de suporte'),
                    content: TextField(
                      controller: d,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Defeito *'),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Abrir'),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  _avisar(
                    context,
                    n.abrir(
                          widget.escolaId ?? u.escolaId ?? 'esc-01',
                          d.text,
                        ) ??
                        'Solicitação aberta',
                  );
                }
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Abrir solicitação'),
            ),
            for (final s in [null, ...StatusOs.values])
              ChoiceChip(
                label: Text(s?.rotulo ?? 'Todas'),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
            TextButton(
              onPressed: () => exportarTabela(
                'Ordens de serviço ${widget.ano}',
                const [
                  'Número',
                  'Unidade',
                  'Solicitante',
                  'Responsável',
                  'Situação',
                  'Abertura',
                  'Defeito',
                ],
                [
                  for (final o in l)
                    [
                      o.numero,
                      escolaPorId(escolas, o.escolaId)?.nome ?? '',
                      o.solicitante,
                      o.responsavel,
                      o.status.rotulo,
                      fmtData(o.criadaEm),
                      o.defeito,
                    ],
                ],
                excel: true,
                unidade: 'Suporte de TI',
              ),
              child: const Text('Relatório'),
            ),
          ],
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma ordem de serviço',
            icone: Icons.computer_outlined,
          ),
        for (final o in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.build_circle_outlined,
              color: o.status == StatusOs.concluido
                  ? CorGestao.success
                  : CorGestao.warning,
            ),
            title: Text(
              '${o.numero} · ${o.defeito}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${escolaPorId(escolas, o.escolaId)?.nome ?? ''} · ${o.status.rotulo} · responsável: ${o.responsavel.isEmpty ? '—' : o.responsavel}',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _detalhe(context, o.id),
          ),
      ],
    );
  }

  void _detalhe(BuildContext context, String id) => showDialog<void>(
    context: context,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final u = ref.watch(usuarioGestaoProvider);
        final o = ref
            .watch(osProvider)
            .firstWhere(
              (x) => x.id == id,
              orElse: () => OrdemServico(
                id: '',
                numero: '',
                escolaId: '',
                solicitante: '',
                defeito: '',
                criadaEm: DateTime.now(),
              ),
            );
        final n = ref.read(osProvider.notifier);
        final escola =
            escolaPorId(ref.read(escolasRedeProvider), o.escolaId)?.nome ?? '';
        final c = {
          'resp': TextEditingController(text: o.responsavel),
          'nf': TextEditingController(text: o.notaFiscal),
          'emp': TextEditingController(text: o.empenho),
          'vp': TextEditingController(
            text: o.valorProdutos == 0 ? '' : '${o.valorProdutos}',
          ),
          'vs': TextEditingController(
            text: o.valorServico == 0 ? '' : '${o.valorServico}',
          ),
        };
        var prev = o.previsao;
        return AlertDialog(
          title: Text('${o.numero} · ${o.status.rotulo}'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '$escola · aberta por ${o.solicitante} em ${fmtData(o.criadaEm)}\n${o.defeito}',
                  ),
                  if (u.daRede) ...[
                    TextField(
                      controller: c['resp'],
                      decoration: const InputDecoration(
                        labelText: 'Funcionário responsável',
                      ),
                    ),
                    TextField(
                      controller: c['nf'],
                      decoration: const InputDecoration(
                        labelText: 'Nota fiscal',
                      ),
                    ),
                    TextField(
                      controller: c['emp'],
                      decoration: const InputDecoration(labelText: 'Empenho'),
                    ),
                    TextField(
                      controller: c['vp'],
                      decoration: const InputDecoration(
                        labelText: 'Valor dos produtos',
                      ),
                    ),
                    TextField(
                      controller: c['vs'],
                      decoration: const InputDecoration(
                        labelText: 'Valor do serviço',
                      ),
                    ),
                    StatefulBuilder(
                      builder: (ctx2, set) => TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx2,
                            initialDate: prev ?? DateTime.now(),
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 365),
                            ),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (d != null) set(() => prev = d);
                        },
                        child: Text(
                          'Previsão: ${prev == null ? '—' : fmtData(prev!)}',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    'Histórico: ${o.historico.join(' · ')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                  if (o.observacaoFinal.isNotEmpty)
                    Text('Conclusão: ${o.observacaoFinal}'),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async => baixarArquivo(
                await gerarPdfDocumento(
                  orgao: orgaoEducacao,
                  unidade: 'Suporte técnico de informática',
                  titulo: 'Ordem de serviço ${o.numero}',
                  texto:
                      'Solicitante: ${o.solicitante} — $escola\nDefeito: ${o.defeito}',
                  campos: [
                    ('Responsável', o.responsavel),
                    (
                      'Previsão',
                      o.previsao == null ? '' : fmtData(o.previsao!),
                    ),
                    ('Nota fiscal', o.notaFiscal),
                    ('Empenho', o.empenho),
                  ],
                  assinaturas: const ['Técnico', 'Solicitante'],
                  emitidoEm: DateTime.now(),
                ),
                'os-${o.numero.replaceAll(RegExp(r'\W+'), '-')}.pdf',
                'application/pdf',
              ),
              child: const Text('Imprimir OS'),
            ),
            if (o.status == StatusOs.solicitado)
              TextButton(
                onPressed: () {
                  final r = n.excluir(o.id);
                  Navigator.pop(ctx);
                  _avisar(context, r ?? 'Solicitação excluída');
                },
                child: const Text('Excluir'),
              ),
            if (u.daRede && o.status != StatusOs.concluido) ...[
              TextButton(
                onPressed: () => n.editar(
                  o.id,
                  responsavel: c['resp']!.text.trim(),
                  notaFiscal: c['nf']!.text.trim(),
                  empenho: c['emp']!.text.trim(),
                  previsao: prev,
                  valorProdutos: double.tryParse(
                    c['vp']!.text.replaceAll(',', '.'),
                  ),
                  valorServico: double.tryParse(
                    c['vs']!.text.replaceAll(',', '.'),
                  ),
                ),
                child: const Text('Salvar'),
              ),
              if (o.status != StatusOs.andamento)
                TextButton(
                  onPressed: () => _avisar(
                    context,
                    n.iniciar(o.id) ?? 'Atendimento iniciado',
                  ),
                  child: const Text('Iniciar atendimento'),
                ),
              if (o.status == StatusOs.andamento)
                FilledButton(
                  onPressed: () async {
                    final t = TextEditingController();
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (c2) => AlertDialog(
                        title: const Text('Concluir'),
                        content: TextField(
                          controller: t,
                          decoration: const InputDecoration(
                            labelText: 'Observações finais *',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c2),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(c2, true),
                            child: const Text('Concluir'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true && context.mounted) {
                      _avisar(context, n.concluir(o.id, t.text) ?? 'Concluída');
                    }
                  },
                  child: const Text('Concluir'),
                ),
            ],
            if (u.daRede && o.status == StatusOs.concluido)
              TextButton(
                onPressed: () => _avisar(
                  context,
                  n.reabrir(o.id, StatusOs.andamento) ??
                      'Voltou para em andamento',
                ),
                child: const Text('Reabrir'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    ),
  );
}
