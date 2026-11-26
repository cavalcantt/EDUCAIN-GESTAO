import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/alimentacao_gestao.dart';
import '../dados/estado_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_frequencia.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

double _num(String s) => double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

const _diasSemana = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta'];

/// Alimentação escolar: produtos, receitas, cardápios e estoque.
class AlimentacaoScreen extends ConsumerStatefulWidget {
  const AlimentacaoScreen({super.key});

  @override
  ConsumerState<AlimentacaoScreen> createState() => _AlimentacaoScreenState();
}

class _AlimentacaoScreenState extends ConsumerState<AlimentacaoScreen> {
  var _aba = 0;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(alimentacaoProvider);
    final alertas = alertasEstoque(e, ref.watch(hojeGestaoProvider));
    const abas = [
      'Cardápios',
      'Receitas',
      'Produtos',
      'Estoque',
      'Alunos atendidos',
    ];
    return PaginaGestao(
      titulo: 'Alimentação escolar',
      subtitulo:
          'Cardápios com cálculo nutricional (TACO) e referência do PNAE',
      children: [
        if (alertas.isNotEmpty)
          CardGestao(
            titulo: 'Avisos do estoque',
            icone: Icons.warning_amber_rounded,
            corIcone: CorGestao.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final a in alertas) Text(a)],
            ),
          ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, a) in abas.indexed)
              ChoiceChip(
                label: Text(a),
                selected: _aba == k,
                onSelected: (_) => setState(() => _aba = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        switch (_aba) {
          0 => const _Cardapios(),
          1 => const _Receitas(),
          2 => const _Produtos(),
          3 => const _Estoque(),
          _ => const _Atendidos(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Tabela de nutrientes com a comparação à referência do PNAE.
class _TabelaNutrientes extends StatelessWidget {
  const _TabelaNutrientes(this.n, {this.ref});
  final Nutrientes n;
  final (double, (double, double), (double, double), (double, double))? ref;

  @override
  Widget build(BuildContext context) {
    String? meta(int i) => ref == null
        ? null
        : switch (i) {
            0 => fmtInt(ref!.$1),
            1 => '${fmtInt(ref!.$3.$1)} a ${fmtInt(ref!.$3.$2)}',
            2 => '${fmtInt(ref!.$4.$1)} a ${fmtInt(ref!.$4.$2)}',
            3 => '${fmtInt(ref!.$2.$1)} a ${fmtInt(ref!.$2.$2)}',
            _ => null,
          };
    bool? ok(int i) => ref == null
        ? null
        : switch (i) {
            0 => (n.kcal - ref!.$1).abs() <= ref!.$1 * .1,
            1 => n.proteina >= ref!.$3.$1 && n.proteina <= ref!.$3.$2,
            2 => n.lipidio >= ref!.$4.$1 && n.lipidio <= ref!.$4.$2,
            3 => n.carboidrato >= ref!.$2.$1 && n.carboidrato <= ref!.$2.$2,
            _ => null,
          };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, r) in Nutrientes.rotulos.indexed)
          Container(
            width: 150,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: ok(i) == null
                    ? CorGestao.border
                    : (ok(i)! ? CorGestao.success : CorGestao.warning),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r,
                  style: const TextStyle(
                    fontSize: 11,
                    color: CorGestao.textSecondary,
                  ),
                ),
                Text(
                  fmtDec(n.valores[i], 1),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (meta(i) != null)
                  Text(
                    'PNAE: ${meta(i)}',
                    style: const TextStyle(fontSize: 11),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Cardapios extends ConsumerStatefulWidget {
  const _Cardapios();

  @override
  ConsumerState<_Cardapios> createState() => _CardapiosState();
}

class _CardapiosState extends ConsumerState<_Cardapios> {
  var _q = '';
  var _percentual = 20;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(alimentacaoProvider);
    final l = [
      for (final c in e.cardapios)
        if (c.nome.toLowerCase().contains(_q)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 260,
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar cardápio por nome',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
              ),
            ),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 20, label: Text('1 refeição (20%)')),
                ButtonSegment(value: 30, label: Text('2 refeições (30%)')),
              ],
              selected: {_percentual},
              onSelectionChanged: (v) => setState(() => _percentual = v.first),
            ),
            FilledButton.icon(
              onPressed: () => _novo(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo cardápio'),
            ),
          ],
        ),
        for (final c in l) _cardapio(e, c),
      ],
    );
  }

  Widget _cardapio(EstadoAlimentacao e, Cardapio c) {
    final r = e.resumo(c);
    final ref0 = referenciaPnae[c.faixa]?[_percentual];
    return CardGestao(
      titulo: c.nome,
      subtitulo:
          '${c.responsavel} · ${fmtData(c.inicio)} a ${fmtData(c.fim)} · ${c.semanas} semana(s) de ${c.dias.length} dia(s) · ${fmtInt(c.alunos)} alunos · ${c.faixa}',
      icone: Icons.restaurant_menu_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Média diária por aluno',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          _TabelaNutrientes(r.media, ref: ref0),
          const SizedBox(height: 8),
          Text(
            'Custo médio diário por aluno ${fmtReais(r.diario, centavos: true)} · semanal (todos os alunos) ${fmtReais(r.semanal, centavos: true)} · total do cardápio ${fmtReais(r.total, centavos: true)}',
          ),
          const SizedBox(height: 8),
          for (final (k, d) in c.dias.indexed) ...[
            Text(
              k < _diasSemana.length ? _diasSemana[k] : 'Dia ${k + 1}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            for (final i in d)
              Text(
                '  ${i.refeicao}: ${i.receitaId != null ? e.receita(i.receitaId!)?.nome ?? i.receitaId : '${e.produto(i.produto ?? '')?.nome ?? i.produto} (${fmtInt(i.gramas)} g)'} — ${fmtInt(e.item(i).n.kcal)} kcal',
                style: const TextStyle(fontSize: 13),
              ),
          ],
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () async => abrirArquivo(
              await gerarPdfTabelaFrequencia(
                orgao: orgaoEducacao,
                titulo: c.nome,
                subtitulo:
                    'Responsável técnica: ${c.responsavel} · vigência ${fmtData(c.inicio)} a ${fmtData(c.fim)} · ${c.faixa}',
                colunas: const [
                  'Dia',
                  'Refeição',
                  'Preparação',
                  'kcal',
                  'Prot. (g)',
                  'Lip. (g)',
                  'Carb. (g)',
                ],
                linhas: [
                  for (final (k, d) in c.dias.indexed)
                    for (final i in d)
                      [
                        k < _diasSemana.length
                            ? _diasSemana[k]
                            : 'Dia ${k + 1}',
                        i.refeicao,
                        i.receitaId != null
                            ? e.receita(i.receitaId!)?.nome ?? ''
                            : e.produto(i.produto ?? '')?.nome ?? '',
                        fmtInt(e.item(i).n.kcal),
                        fmtDec(e.item(i).n.proteina),
                        fmtDec(e.item(i).n.lipidio),
                        fmtDec(e.item(i).n.carboidrato),
                      ],
                ],
                legenda: 'Composição: TACO 4ª ed. (NEPA/UNICAMP). Referência: Res. CD/FNDE 6/2020, Anexo IV.',
              ),
              'application/pdf',
            ),
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Imprimir cardápio'),
          ),
        ],
      ),
    );
  }

  Future<void> _novo() async {
    final e = ref.read(alimentacaoProvider);
    final nome = TextEditingController(),
        resp = TextEditingController(),
        alunos = TextEditingController(text: '100'),
        semanas = TextEditingController(text: '4');
    var faixa = referenciaPnae.keys.elementAt(1);
    final dias = [for (var i = 0; i < 5; i++) <ItemCardapio>[]];
    var dia = 0;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Novo cardápio'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nome,
                    decoration: const InputDecoration(
                      labelText: 'Identificação *',
                    ),
                  ),
                  TextField(
                    controller: resp,
                    decoration: const InputDecoration(
                      labelText: 'Nutricionista responsável *',
                    ),
                  ),
                  TextField(
                    controller: alunos,
                    decoration: const InputDecoration(
                      labelText: 'Alunos atendidos',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  TextField(
                    controller: semanas,
                    decoration: const InputDecoration(labelText: 'Semanas'),
                    keyboardType: TextInputType.number,
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: faixa,
                    decoration: const InputDecoration(
                      labelText: 'Faixa (referência PNAE)',
                    ),
                    items: [
                      for (final f in referenciaPnae.keys)
                        DropdownMenuItem(value: f, child: Text(f)),
                    ],
                    onChanged: (v) => set(() => faixa = v ?? faixa),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final (k, d) in _diasSemana.indexed)
                        ChoiceChip(
                          label: Text('$d (${dias[k].length})'),
                          selected: dia == k,
                          onSelected: (_) => set(() => dia = k),
                        ),
                    ],
                  ),
                  for (final (k, i) in dias[dia].indexed)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${i.refeicao}: ${i.receitaId != null ? e.receita(i.receitaId!)?.nome : '${e.produto(i.produto!)?.nome} (${fmtInt(i.gramas)} g)'}',
                          ),
                        ),
                        IconButton(
                          onPressed: () => set(() => dias[dia].removeAt(k)),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  const Text('Receitas:'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in e.receitas)
                        ActionChip(
                          label: Text(r.nome),
                          onPressed: () => set(
                            () => dias[dia].add(
                              ItemCardapio('Almoço', receitaId: r.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Text('Produtos complementares (porção de 80 g):'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in e.produtos)
                        if (p.tipo == 'Fruta' || p.tipo == 'Proteína')
                          ActionChip(
                            label: Text(p.nome),
                            onPressed: () => set(
                              () => dias[dia].add(
                                ItemCardapio(
                                  p.tipo == 'Fruta' ? 'Sobremesa' : 'Almoço',
                                  produto: p.codigo,
                                  gramas: 80,
                                ),
                              ),
                            ),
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
                final hoje = ref.read(hojeGestaoProvider);
                final s = int.tryParse(semanas.text) ?? 1;
                final r = ref
                    .read(alimentacaoProvider.notifier)
                    .salvarCardapio(
                      Cardapio(
                        id: 'cd-${e.cardapios.length + 1}',
                        nome: nome.text.trim(),
                        responsavel: resp.text.trim(),
                        inicio: hoje,
                        fim: hoje.add(Duration(days: s * 7)),
                        semanas: s,
                        alunos: int.tryParse(alunos.text) ?? 0,
                        faixa: faixa,
                        dias: [
                          for (final d in dias)
                            if (d.isNotEmpty) [...d],
                        ],
                      ),
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Receitas extends ConsumerWidget {
  const _Receitas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(alimentacaoProvider);
    final n = ref.read(alimentacaoProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloSecao('Tipos de receita'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in e.tipos) Chip(label: Text(t)),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Novo tipo'),
              onPressed: () async {
                final c = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Tipo de receita'),
                    content: TextField(
                      controller: c,
                      decoration: const InputDecoration(labelText: 'Nome *'),
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Salvar'),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  final r = n.tipoReceita(c.text);
                  if (r != null) _avisar(context, r);
                }
              },
            ),
          ],
        ),
        TituloSecao(
          'Receitas',
          acao: TextButton.icon(
            onPressed: () => _nova(context, ref),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Nova receita'),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Receitas disponíveis',
                const [
                  'Receita',
                  'Tipo',
                  'Unidade',
                  'Produtos (g por porção)',
                  'kcal',
                  'Custo por porção',
                  'Modo de preparo',
                ],
                [
                  for (final r in e.receitas)
                    [
                      r.nome,
                      r.tipo,
                      r.escolaId == null
                          ? 'Rede'
                          : escolaPorId(
                                  ref.read(escolasRedeProvider),
                                  r.escolaId!,
                                )?.nome ??
                                '',
                      r.ingredientes.entries
                          .map(
                            (i) =>
                                '${e.produto(i.key)?.nome ?? i.key} ${fmtDec(i.value)} g',
                          )
                          .join('; '),
                      fmtInt(e.porcao(r).n.kcal),
                      fmtReais(e.porcao(r).custo, centavos: true),
                      r.modoPreparo,
                    ],
                ],
                excel: false,
                unidade: 'Alimentação escolar',
              ),
              child: const Text('Relatório de receitas'),
            ),
          ],
        ),
        for (final r in e.receitas)
          CardGestao(
            titulo: '${r.nome} · ${r.tipo}',
            subtitulo:
                'Custo por porção ${fmtReais(e.porcao(r).custo, centavos: true)}',
            icone: Icons.soup_kitchen_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.ingredientes.entries
                      .map(
                        (i) =>
                            '${e.produto(i.key)?.nome ?? i.key}: ${fmtDec(i.value)} g',
                      )
                      .join(' · '),
                ),
                if (r.modoPreparo.isNotEmpty)
                  Text(
                    'Modo de preparo: ${r.modoPreparo}',
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                const SizedBox(height: 6),
                _TabelaNutrientes(e.porcao(r).n),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    final e = ref.read(alimentacaoProvider);
    final nome = TextEditingController(), preparo = TextEditingController();
    var tipo = e.tipos.first;
    final gramas = <String, TextEditingController>{};
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nova receita'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nome,
                    decoration: const InputDecoration(labelText: 'Nome *'),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: tipo,
                    decoration: const InputDecoration(labelText: 'Tipo'),
                    items: [
                      for (final t in e.tipos)
                        DropdownMenuItem(value: t, child: Text(t)),
                    ],
                    onChanged: (v) => set(() => tipo = v ?? tipo),
                  ),
                  const SizedBox(height: 8),
                  const Text('Produtos (gramas por porção):'),
                  for (final p in e.produtos)
                    Row(
                      children: [
                        Expanded(child: Text(p.nome)),
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: gramas.putIfAbsent(
                              p.codigo,
                              TextEditingController.new,
                            ),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: 'g'),
                          ),
                        ),
                      ],
                    ),
                  TextField(
                    controller: preparo,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Modo de preparo',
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
                final r = ref
                    .read(alimentacaoProvider.notifier)
                    .salvarReceita(
                      Receita(
                        id: 'rc-${e.receitas.length + 1}',
                        nome: nome.text.trim(),
                        tipo: tipo,
                        ingredientes: {
                          for (final MapEntry(:key, :value) in gramas.entries)
                            if (_num(value.text) > 0) key: _num(value.text),
                        },
                        modoPreparo: preparo.text.trim(),
                      ),
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Produtos extends ConsumerStatefulWidget {
  const _Produtos();

  @override
  ConsumerState<_Produtos> createState() => _ProdutosState();
}

class _ProdutosState extends ConsumerState<_Produtos> {
  var _q = '';

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(alimentacaoProvider);
    final l = [
      for (final p in e.produtos)
        if ('${p.codigo} ${p.nome} ${p.unidade} ${p.tipo} ${p.valor}'
            .toLowerCase()
            .contains(_q))
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Código, nome, unidade, tipo ou valor',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _editar(null),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo produto'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Produtos cadastrados',
                const [
                  'Código',
                  'ProdutoAlimento',
                  'Unidade',
                  'Tipo',
                  'Embalagem',
                  'Valor',
                  'Estoque',
                  'Mínimo',
                  'Validade',
                  'kcal/100 g',
                ],
                [
                  for (final p in l)
                    [
                      p.codigo,
                      p.nome,
                      p.unidade,
                      p.tipo,
                      p.embalagem,
                      fmtReais(p.valor, centavos: true),
                      fmtDec(p.estoque),
                      fmtDec(p.estoqueMinimo),
                      p.validade == null ? '—' : fmtData(p.validade!),
                      fmtInt(p.por100g.kcal),
                    ],
                ],
                excel: true,
                unidade: 'Alimentação escolar',
              ),
              child: const Text('Relatório'),
            ),
          ],
        ),
        for (final p in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              p.perecivel ? Icons.eco_rounded : Icons.inventory_2_rounded,
              color: p.estoque <= p.estoqueMinimo ? CorGestao.danger : null,
            ),
            title: Text('${p.codigo} · ${p.nome}'),
            subtitle: Text(
              '${p.tipo} · ${p.embalagem} · ${fmtReais(p.valor, centavos: true)}/${p.unidade} · estoque ${fmtDec(p.estoque)} (mín. ${fmtDec(p.estoqueMinimo)})${p.validade == null ? '' : ' · validade ${fmtData(p.validade!)}'}\n100 g: ${fmtInt(p.por100g.kcal)} kcal · P ${fmtDec(p.por100g.proteina)} · L ${fmtDec(p.por100g.lipidio)} · C ${fmtDec(p.por100g.carboidrato)} · fibra ${fmtDec(p.por100g.fibra)} · Ca ${fmtInt(p.por100g.calcio)} · Fe ${fmtDec(p.por100g.ferro)} · Na ${fmtInt(p.por100g.sodio)} · vit. C ${fmtDec(p.por100g.vitaminaC)}',
            ),
            trailing: IconButton(
              tooltip: 'Editar',
              onPressed: () => _editar(p),
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
      ],
    );
  }

  Future<void> _editar(ProdutoAlimento? p) async {
    const rotulos = [
      'Código próprio *',
      'Nome *',
      'Unidade de medida',
      'Tipo',
      'Embalagem',
      'Valor (R\$ por unidade)',
      'Estoque mínimo',
      'Calorias (kcal/100 g)',
      'Proteínas (g)',
      'Lipídios (g)',
      'Carboidratos (g)',
      'Fibras (g)',
      'Cálcio (mg)',
      'Ferro (mg)',
      'Sódio (mg)',
      'Vitamina C (mg)',
    ];
    final ini = p == null
        ? ['', '', 'kg', 'Gênero', '', '', '0', ...List.filled(9, '0')]
        : [
            p.codigo,
            p.nome,
            p.unidade,
            p.tipo,
            p.embalagem,
            '${p.valor}',
            '${p.estoqueMinimo}',
            for (final v in p.por100g.valores) '$v',
          ];
    final cs = [
      for (final (k, _) in rotulos.indexed) TextEditingController(text: ini[k]),
    ];
    var perecivel = p?.perecivel ?? false;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(p == null ? 'Novo produto' : 'Editar produto'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (k, r) in rotulos.indexed)
                    TextField(
                      controller: cs[k],
                      decoration: InputDecoration(labelText: r),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Perecível'),
                    value: perecivel,
                    onChanged: (v) => set(() => perecivel = v),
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
                final v = [for (final c in cs) c.text];
                final r = ref
                    .read(alimentacaoProvider.notifier)
                    .salvarProduto(
                      ProdutoAlimento(
                        codigo: v[0].trim(),
                        nome: v[1].trim(),
                        unidade: v[2].trim(),
                        tipo: v[3].trim(),
                        embalagem: v[4].trim(),
                        valor: _num(v[5]),
                        estoqueMinimo: _num(v[6]),
                        por100g: Nutrientes(
                          kcal: _num(v[7]),
                          proteina: _num(v[8]),
                          lipidio: _num(v[9]),
                          carboidrato: _num(v[10]),
                          fibra: _num(v[11]),
                          calcio: _num(v[12]),
                          ferro: _num(v[13]),
                          sodio: _num(v[14]),
                          vitaminaC: _num(v[15]),
                        ),
                        perecivel: perecivel,
                        validade: p?.validade,
                        estoque: p?.estoque ?? 0,
                      ),
                      codigoAnterior: p?.codigo,
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Estoque extends ConsumerWidget {
  const _Estoque();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(alimentacaoProvider);
    final n = ref.read(alimentacaoProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    Future<void> movimento(ProdutoAlimento p, bool entrada) async {
      final q = TextEditingController(), val = TextEditingController();
      var destino = DestinoSaida.unidade;
      String? escola = escolas.firstOrNull?.id;
      String? erro;
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
            title: Text('${entrada ? 'Entrada' : 'Saída'} — ${p.nome}'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: q,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Quantidade (${p.unidade}) *',
                    ),
                  ),
                  if (entrada && p.perecivel)
                    TextField(
                      controller: val,
                      decoration: const InputDecoration(
                        labelText: 'Validade do lote (dd/mm/aaaa) *',
                      ),
                    ),
                  if (!entrada) ...[
                    DropdownButtonFormField<DestinoSaida>(
                      isExpanded: true,
                      initialValue: destino,
                      decoration: const InputDecoration(labelText: 'Destino'),
                      items: [
                        for (final d in DestinoSaida.values)
                          DropdownMenuItem(value: d, child: Text(d.rotulo)),
                      ],
                      onChanged: (v) => set(() => destino = v ?? destino),
                    ),
                    if (destino == DestinoSaida.unidade)
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: escola,
                        decoration: const InputDecoration(labelText: 'Unidade'),
                        items: [
                          for (final x in escolas)
                            DropdownMenuItem(value: x.id, child: Text(x.nome)),
                        ],
                        onChanged: (v) => set(() => escola = v),
                      ),
                  ],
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
                  DateTime? validade;
                  final d = val.text.split('/');
                  if (d.length == 3) {
                    validade = DateTime.tryParse(
                      '${d[2]}-${d[1].padLeft(2, '0')}-${d[0].padLeft(2, '0')}',
                    );
                  }
                  final r = entrada
                      ? n.entrada(p.codigo, _num(q.text), validade: validade)
                      : n.saida(
                          p.codigo,
                          _num(q.text),
                          destino,
                          nome: destino == DestinoSaida.unidade
                              ? escolaPorId(escolas, escola ?? '')?.nome ?? ''
                              : destino.rotulo,
                        );
                  r == null ? Navigator.pop(ctx) : set(() => erro = r);
                },
                child: const Text('Registrar'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloSecao('Central de estoque'),
        for (final p in e.produtos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p.nome),
            subtitle: Text(
              '${fmtDec(p.estoque)} ${p.unidade} · mínimo ${fmtDec(p.estoqueMinimo)} · ${p.perecivel ? 'perecível' : 'não perecível'} · usado em ${e.cardapios.where((c) => c.dias.any((d) => d.any((i) => i.produto == p.codigo || (e.receita(i.receitaId ?? '')?.ingredientes.containsKey(p.codigo) ?? false)))).length} cardápio(s)',
            ),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Entrada',
                  onPressed: () => movimento(p, true),
                  icon: const Icon(
                    Icons.add_box_outlined,
                    color: CorGestao.success,
                  ),
                ),
                IconButton(
                  tooltip: 'Saída',
                  onPressed: () => movimento(p, false),
                  icon: const Icon(
                    Icons.indeterminate_check_box_outlined,
                    color: CorGestao.danger,
                  ),
                ),
              ],
            ),
          ),
        TituloSecao('Entradas e saídas'),
        if (e.movimentos.isEmpty) const Text('Nenhum movimento registrado.'),
        for (final m in e.movimentos.reversed)
          Text(
            '${fmtData(m.em)} · ${e.produto(m.produto)?.nome ?? m.produto} · ${m.quantidade > 0 ? '+' : ''}${fmtDec(m.quantidade)}${m.destino == null ? '' : ' · ${m.destino!.rotulo}${m.destinoNome.isEmpty ? '' : ' (${m.destinoNome})'}'}${m.validade == null ? '' : ' · validade ${fmtData(m.validade!)}'} · ${m.usuario}',
          ),
      ],
    );
  }
}

class _Atendidos extends ConsumerWidget {
  const _Atendidos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turmas = ref.watch(turmasProvider);
    final escolas = ref.watch(escolasProvider);
    final q = <(String, String), int>{};
    for (final t in turmas) {
      q[(t.escolaId, t.etapa.curto)] =
          (q[(t.escolaId, t.etapa.curto)] ?? 0) + t.qtdAlunos;
    }
    final linhas = [
      for (final MapEntry(key: (e, et), value: n) in q.entries)
        [escolaPorId(escolas, e)?.nome ?? e, et, '$n'],
    ]..sort((a, b) => a[0].compareTo(b[0]));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton(
          onPressed: () => exportarTabela(
            'Alunos por unidade e etapa',
            const ['Unidade', 'Etapa', 'Alunos'],
            linhas,
            excel: true,
            unidade: 'Alimentação escolar',
          ),
          child: const Text('Exportar'),
        ),
        for (final l in linhas) Text('${l[0]} · ${l[1]}: ${l[2]} alunos'),
      ],
    );
  }
}
