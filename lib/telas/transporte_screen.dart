import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/indicacoes_gestao.dart'
    show coordenadasEscolas, coordenadasRuas;
import '../dados/modelos_gestao.dart';
import '../dados/transporte_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'mapa_espera_screen.dart' show mostrarTilesProvider;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

/// Formulário simples: devolve os textos na ordem dos rótulos.
Future<List<String>?> _form(
  BuildContext context,
  String titulo,
  List<String> rotulos, {
  List<String> iniciais = const [],
}) async {
  final cs = [
    for (final (k, _) in rotulos.indexed)
      TextEditingController(text: k < iniciais.length ? iniciais[k] : ''),
  ];
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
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
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  return ok == true ? [for (final c in cs) c.text.trim()] : null;
}

Future<String?> _escolher(
  BuildContext context,
  String titulo,
  List<(String, String)> opcoes,
) => showDialog<String>(
  context: context,
  builder: (ctx) => SimpleDialog(
    title: Text(titulo),
    children: [
      for (final (v, r) in opcoes)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, v),
          child: Text(r),
        ),
    ],
  ),
);

Color corStatusVeiculo(StatusVeiculo s) => switch (s) {
  StatusVeiculo.transito => CorGestao.success,
  StatusVeiculo.parado => CorGestao.warning,
  StatusVeiculo.atrasado => CorGestao.danger,
  StatusVeiculo.finalizado => CorGestao.textSecondary,
};

const _centro = LatLng(-21.2556, -50.6450);

/// Transporte escolar: requisições, rotas, viagens, frota, mapa ao vivo,
/// manutenção/abastecimento e relatórios.
class TransporteScreen extends ConsumerStatefulWidget {
  const TransporteScreen({super.key});

  @override
  ConsumerState<TransporteScreen> createState() => _TransporteScreenState();
}

class _TransporteScreenState extends ConsumerState<TransporteScreen> {
  var _aba = 0;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final abas = u.daRede
        ? const [
            'Requisições',
            'Rotas',
            'Viagens',
            'Frota e motoristas',
            'Mapa ao vivo',
            'Manutenção e abastecimento',
            'Relatórios',
          ]
        : const ['Requisições', 'Rotas', 'Mapa ao vivo'];
    final aba = _aba.clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Transporte escolar',
      subtitulo: 'Requisições, rotas com km útil e ocioso, viagens e frota',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, a) in abas.indexed)
              ChoiceChip(
                label: Text(a),
                selected: aba == k,
                onSelected: (_) => setState(() => _aba = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        switch (abas[aba]) {
          'Requisições' => const _Requisicoes(),
          'Rotas' => const _Rotas(),
          'Viagens' => const _Viagens(),
          'Frota e motoristas' => const _Frota(),
          'Mapa ao vivo' => const _MapaVivo(),
          'Manutenção e abastecimento' => const _Manutencao(),
          _ => const _Relatorios(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Requisicoes extends ConsumerWidget {
  const _Requisicoes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(transporteProvider);
    final n = ref.read(transporteProvider.notifier);
    final alunos = ref.watch(alunosRedeProvider);
    final escolas = ref.watch(escolasRedeProvider);
    String aluno(String id) =>
        alunos.where((a) => a.id == id).firstOrNull?.nome ?? id;
    final l = [
      for (final r in e.requisicoes.reversed)
        if (u.daRede || r.escolaId == u.escolaId) r,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!u.daRede)
          FilledButton.icon(
            onPressed: () async {
              final candidatos = [
                for (final a in alunos)
                  if (a.escolaId == u.escolaId && e.viagemDoAluno(a.id) == null)
                    (a.id, a.nome),
              ];
              final id = await _escolher(context, 'Aluno', candidatos);
              if (id == null || !context.mounted) return;
              final r = await _form(context, 'Solicitar transporte', const [
                'Motivo *',
              ]);
              if (r == null || !context.mounted) return;
              _avisar(
                context,
                n.requisitar(id, u.escolaId ?? '', r[0]) ??
                    'Requisição enviada à Secretaria',
              );
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Solicitar transporte'),
          ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma requisição',
            icone: Icons.directions_bus_outlined,
          ),
        for (final r in l)
          CardGestao(
            titulo: aluno(r.alunoId),
            subtitulo:
                '${escolaPorId(escolas, r.escolaId)?.nome ?? r.escolaId} · ${fmtData(r.em)} · ${r.motivo}',
            icone: Icons.directions_bus_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EtiquetaGestao(
                  r.status.rotulo,
                  cor: switch (r.status) {
                    StatusRequisicao.pendente => CorGestao.warning,
                    StatusRequisicao.aceita => CorGestao.success,
                    StatusRequisicao.recusada => CorGestao.danger,
                  },
                ),
                if (r.viagemId != null)
                  Text('Incluído na viagem ${r.viagemId}'),
                if (r.justificativa.isNotEmpty)
                  Text(
                    'Justificativa: ${r.justificativa}',
                    style: const TextStyle(color: CorGestao.danger),
                  ),
                if (u.daRede && r.status == StatusRequisicao.pendente)
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () async {
                          final v = await _escolher(
                            context,
                            'Incluir na viagem',
                            [
                              for (final v in e.viagens)
                                (
                                  v.id,
                                  '${v.id} · ${e.rota(v.rota)?.nome ?? v.rota} · ${v.alunos.length}/${e.veiculo(v.patrimonio)?.capacidade ?? 0}',
                                ),
                            ],
                          );
                          if (v != null && context.mounted) {
                            _avisar(
                              context,
                              n.aceitar(r.id, v) ??
                                  'Aceita: aluno incluído na viagem $v',
                            );
                          }
                        },
                        child: const Text('Aceitar'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          final t = await _form(
                            context,
                            'Recusar requisição',
                            const ['Justificativa *'],
                          );
                          if (t != null && context.mounted) {
                            _avisar(
                              context,
                              n.recusar(r.id, t[0]) ?? 'Recusada',
                            );
                          }
                        },
                        child: const Text('Recusar'),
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

class _Rotas extends ConsumerStatefulWidget {
  const _Rotas();

  @override
  ConsumerState<_Rotas> createState() => _RotasState();
}

class _RotasState extends ConsumerState<_Rotas> {
  var _q = '';
  String? _sel;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(transporteProvider);
    final n = ref.read(transporteProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    final l = [
      for (final r in e.rotas)
        if ((u.daRede || r.escolaId == u.escolaId) &&
            '${r.codigo} ${r.nome}'.toLowerCase().contains(_q))
          r,
    ];
    final sel = l.where((r) => r.codigo == _sel).firstOrNull ?? l.firstOrNull;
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
                  labelText: 'Procurar por código ou nome',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
              ),
            ),
            if (u.daRede)
              FilledButton.icon(
                onPressed: () => _nova(escolas),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nova rota'),
              ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Rotas do transporte escolar',
                const [
                  'Código',
                  'Nome',
                  'Bairro inicial',
                  'Bairro final',
                  'Km ida',
                  'Km volta',
                  'Km ocioso',
                  'Km total',
                  'Homologação',
                ],
                [
                  for (final r in l)
                    [
                      r.codigo,
                      r.nome,
                      r.bairroInicial,
                      r.bairroFinal,
                      fmtDec(kmRota(r).ida, 2),
                      fmtDec(kmRota(r).volta, 2),
                      fmtDec(kmRota(r).ocioso, 2),
                      fmtDec(kmRota(r).total, 2),
                      r.homologadaEm == null ? '—' : fmtData(r.homologadaEm!),
                    ],
                ],
                excel: true,
                unidade: 'Transporte escolar',
              ),
              child: const Text('Exportar'),
            ),
          ],
        ),
        for (final r in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            selected: r.codigo == sel?.codigo,
            onTap: () => setState(() => _sel = r.codigo),
            leading: const Icon(Icons.route_rounded),
            title: Text('${r.codigo} · ${r.nome}'),
            subtitle: Text(
              '${r.bairroInicial} → ${r.bairroFinal} · ida ${fmtDec(kmRota(r).ida, 1)} km · volta ${fmtDec(kmRota(r).volta, 1)} km · útil ${fmtDec(kmRota(r).util, 1)} · ocioso ${fmtDec(kmRota(r).ocioso, 1)} · total ${fmtDec(kmRota(r).total, 1)} km/dia${r.homologadaEm == null ? '' : ' · homologada em ${fmtData(r.homologadaEm!)}'}',
            ),
            trailing: u.daRede
                ? IconButton(
                    tooltip: 'Excluir',
                    onPressed: () => _avisar(
                      context,
                      n.excluirRota(r.codigo) ?? 'Rota excluída',
                    ),
                    icon: const Icon(Icons.delete_outline),
                  )
                : null,
          ),
        if (sel != null) ...[
          TituloSecao('Percurso — ${sel.codigo}'),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 360,
              child: FlutterMap(
                key: ValueKey(sel.codigo),
                options: MapOptions(
                  initialCenter: LatLng(
                    sel.paradas.first.ponto.$1,
                    sel.paradas.first.ponto.$2,
                  ),
                  initialZoom: 14,
                ),
                children: [
                  if (ref.watch(mostrarTilesProvider))
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'app.educain.gestao',
                    ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [
                          LatLng(sel.garagem.$1, sel.garagem.$2),
                          for (final p in sel.paradas)
                            LatLng(p.ponto.$1, p.ponto.$2),
                          if (coordenadasEscolas[sel.escolaId] case final c?)
                            LatLng(c.$1, c.$2),
                        ],
                        strokeWidth: 4,
                        color: CorGestao.primary,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(sel.garagem.$1, sel.garagem.$2),
                        width: 30,
                        height: 30,
                        child: const Tooltip(
                          message: 'Garagem',
                          child: Icon(
                            Icons.garage_rounded,
                            color: CorGestao.textSecondary,
                          ),
                        ),
                      ),
                      for (final (k, p) in sel.paradas.indexed)
                        Marker(
                          point: LatLng(p.ponto.$1, p.ponto.$2),
                          width: 28,
                          height: 28,
                          child: Tooltip(
                            message: p.endereco,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: CorGestao.laranja,
                              child: Text(
                                '${k + 1}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (coordenadasEscolas[sel.escolaId] case final c?)
                        Marker(
                          point: LatLng(c.$1, c.$2),
                          width: 32,
                          height: 32,
                          child: const Icon(
                            Icons.school_rounded,
                            color: CorGestao.primary,
                            size: 30,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final (k, (_, km)) in trechos(sel).indexed)
            Text(
              '${k + 1}. ${sel.paradas[k].endereco} → ${k + 1 < sel.paradas.length ? 'próxima parada' : escolaPorId(escolas, sel.escolaId)?.nome ?? 'escola'}: ${fmtDec(km, 2)} km',
              style: const TextStyle(fontSize: 13),
            ),
          const Text(
            'Km calculados automaticamente pelos pontos (linha reta × 1,3). Útil: com alunos; ocioso: garagem ↔ 1ª parada e escola ↔ garagem; ida e volta somadas no total do dia.',
            style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
          ),
        ],
      ],
    );
  }

  Future<void> _nova(List<EscolaMunicipal> escolas) async {
    final cs = [for (var i = 0; i < 4; i++) TextEditingController()];
    final paradas = <String>[];
    var escola = escolas
        .where((e) => coordenadasEscolas.containsKey(e.id))
        .firstOrNull
        ?.id;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nova rota'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (k, r) in const [
                    'Código *',
                    'Nome *',
                    'Bairro inicial',
                    'Bairro final',
                  ].indexed)
                    TextField(
                      controller: cs[k],
                      decoration: InputDecoration(labelText: r),
                    ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: escola,
                    decoration: const InputDecoration(
                      labelText: 'Escola atendida',
                    ),
                    items: [
                      for (final e in escolas)
                        if (coordenadasEscolas.containsKey(e.id))
                          DropdownMenuItem(value: e.id, child: Text(e.nome)),
                    ],
                    onChanged: (v) => set(() => escola = v),
                  ),
                  const SizedBox(height: 8),
                  const Text('Paradas, na ordem (toque para incluir):'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in coordenadasRuas.keys)
                        if (!paradas.contains(r))
                          ActionChip(
                            label: Text(r),
                            onPressed: () => set(() => paradas.add(r)),
                          ),
                    ],
                  ),
                  for (final (k, r) in paradas.indexed)
                    Row(
                      children: [
                        Expanded(child: Text('${k + 1}. $r')),
                        IconButton(
                          onPressed: () => set(() => paradas.removeAt(k)),
                          icon: const Icon(Icons.close_rounded, size: 18),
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
                final r = ref
                    .read(transporteProvider.notifier)
                    .salvarRota(
                      RotaTransporte(
                        codigo: cs[0].text.trim(),
                        nome: cs[1].text.trim(),
                        bairroInicial: cs[2].text.trim(),
                        bairroFinal: cs[3].text.trim(),
                        garagem:
                            ref
                                .read(transporteProvider)
                                .rotas
                                .firstOrNull
                                ?.garagem ??
                            coordenadasRuas.values.first,
                        paradas: [
                          for (final p in paradas)
                            Parada(
                              p,
                              '$p — Guararapes, SP, Brasil',
                              coordenadasRuas[p]!,
                            ),
                        ],
                        escolaId: escola ?? '',
                        homologadaEm: DateTime.now(),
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

class _Viagens extends ConsumerStatefulWidget {
  const _Viagens();

  @override
  ConsumerState<_Viagens> createState() => _ViagensState();
}

class _ViagensState extends ConsumerState<_Viagens> {
  var _q = '';

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(transporteProvider);
    final l = [
      for (final v in e.viagens)
        if ('${v.rota} ${v.patrimonio} ${v.idaInicio} ${v.idaFim} ${v.voltaInicio} ${v.voltaFim}'
            .toLowerCase()
            .contains(_q))
          v,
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
                  labelText: 'Rota, patrimônio ou horário',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _editar(null),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova viagem'),
            ),
          ],
        ),
        for (final v in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule_rounded),
            title: Text(
              '${v.id} · ${e.rota(v.rota)?.nome ?? v.rota} · ${v.patrimonio}',
            ),
            subtitle: Text(
              'Ida ${v.idaInicio}–${v.idaFim} · volta ${v.voltaInicio}–${v.voltaFim} · ${e.motoristas.where((m) => m.id == v.motoristaId).firstOrNull?.nome ?? ''} · ${v.alunos.length}/${e.veiculo(v.patrimonio)?.capacidade ?? 0} alunos',
            ),
            trailing: IconButton(
              tooltip: 'Alterar',
              onPressed: () => _editar(v),
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
      ],
    );
  }

  Future<void> _editar(Viagem? v) async {
    final e = ref.read(transporteProvider);
    if (e.rotas.isEmpty || e.veiculos.isEmpty || e.motoristas.isEmpty) return;
    var rota = v?.rota ?? e.rotas.first.codigo;
    var pat = v?.patrimonio ?? e.veiculos.first.patrimonio;
    var mot = v?.motoristaId ?? e.motoristas.first.id;
    final hs = [
      for (final x in [v?.idaInicio, v?.idaFim, v?.voltaInicio, v?.voltaFim])
        TextEditingController(text: x ?? ''),
    ];
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(v == null ? 'Nova viagem' : 'Alterar ${v.id}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: rota,
                    decoration: const InputDecoration(labelText: 'Rota'),
                    items: [
                      for (final r in e.rotas)
                        DropdownMenuItem(
                          value: r.codigo,
                          child: Text('${r.codigo} · ${r.nome}'),
                        ),
                    ],
                    onChanged: (x) => set(() => rota = x ?? rota),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: pat,
                    decoration: const InputDecoration(
                      labelText: 'Veículo (patrimônio)',
                    ),
                    items: [
                      for (final x in e.veiculos)
                        DropdownMenuItem(
                          value: x.patrimonio,
                          child: Text('${x.patrimonio} · ${x.placa}'),
                        ),
                    ],
                    onChanged: (x) => set(() => pat = x ?? pat),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: mot,
                    decoration: const InputDecoration(labelText: 'Motorista'),
                    items: [
                      for (final m in e.motoristas)
                        DropdownMenuItem(value: m.id, child: Text(m.nome)),
                    ],
                    onChanged: (x) => set(() => mot = x ?? mot),
                  ),
                  for (final (k, r) in const [
                    'Ida — início (HH:mm)',
                    'Ida — fim',
                    'Volta — início',
                    'Volta — fim',
                  ].indexed)
                    TextField(
                      controller: hs[k],
                      decoration: InputDecoration(labelText: r),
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
                    .read(transporteProvider.notifier)
                    .salvarViagem(
                      Viagem(
                        id:
                            v?.id ??
                            'V${(e.viagens.length + 1).toString().padLeft(2, '0')}',
                        rota: rota,
                        patrimonio: pat,
                        motoristaId: mot,
                        idaInicio: hs[0].text.trim(),
                        idaFim: hs[1].text.trim(),
                        voltaInicio: hs[2].text.trim(),
                        voltaFim: hs[3].text.trim(),
                        alunos: v?.alunos ?? const {},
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

class _Frota extends ConsumerWidget {
  const _Frota();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(transporteProvider);
    final n = ref.read(transporteProvider.notifier);
    final hoje = ref.watch(hojeGestaoProvider);
    String venc(DateTime d) => d.isBefore(hoje)
        ? 'VENCIDO em ${fmtData(d)}'
        : d.difference(hoje).inDays <= 30
        ? 'vence em ${fmtData(d)}'
        : fmtData(d);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloSecao(
          'Tipos de veículo',
          acao: TextButton(
            onPressed: () async {
              final r = await _form(context, 'Tipo de veículo', const [
                'Código *',
                'Nome *',
                'Máximo de passageiros *',
              ]);
              if (r == null || r[0].isEmpty || r[1].isEmpty) return;
              n.tipo(TipoVeiculo(r[0], r[1], int.tryParse(r[2]) ?? 0));
            },
            child: const Text('Incluir'),
          ),
        ),
        for (final t in e.tipos)
          Text('${t.codigo} · ${t.nome} · até ${t.maxPassageiros} passageiros'),
        TituloSecao(
          'Combustíveis',
          acao: TextButton(
            onPressed: () async {
              final r = await _form(context, 'Combustível', const [
                'Código *',
                'Nome *',
              ]);
              if (r != null && r[0].isNotEmpty && r[1].isNotEmpty) {
                n.combustivel(r[0], r[1]);
              }
            },
            child: const Text('Incluir'),
          ),
        ),
        Text(e.combustiveis.map((c) => '${c.$1} ${c.$2}').join(' · ')),
        TituloSecao(
          'Veículos',
          acao: TextButton(
            onPressed: () async {
              final r = await _form(context, 'Veículo', const [
                'Patrimônio *',
                'Código do tipo *',
                'Modelo',
                'Placa (ABC1D23) *',
                'RENAVAM',
                'Chassi',
                'Cor',
                'Combustível',
                'Capacidade',
                'Verba',
                'Frota própria? (s/n)',
              ]);
              if (r == null || !context.mounted) return;
              final erro = n.salvarVeiculo(
                Veiculo(
                  patrimonio: r[0],
                  tipo: r[1],
                  modelo: r[2],
                  placa: r[3].toUpperCase(),
                  renavam: r[4],
                  chassi: r[5],
                  cor: r[6],
                  combustivel: r[7],
                  capacidade: int.tryParse(r[8]) ?? 0,
                  verba: r[9],
                  frotaPropria: !r[10].toLowerCase().startsWith('n'),
                ),
              );
              if (erro != null) _avisar(context, erro);
            },
            child: const Text('Incluir'),
          ),
        ),
        for (final v in e.veiculos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.directions_bus_rounded,
              color: v.frotaPropria ? CorGestao.primary : CorGestao.laranja,
            ),
            title: Text('${v.patrimonio} · ${v.modelo} · ${v.placa}'),
            subtitle: Text(
              '${e.tipos.where((t) => t.codigo == v.tipo).firstOrNull?.nome ?? v.tipo} · ${v.capacidade} lugares · RENAVAM ${v.renavam} · chassi ${v.chassi} · ${v.cor} · ${v.combustivel} · ${v.verba} · ${v.frotaPropria ? 'frota própria' : 'terceirizada'}',
            ),
          ),
        TituloSecao(
          'Motoristas',
          acao: TextButton(
            onPressed: () async {
              final r = await _form(context, 'Motorista', const [
                'Nome *',
                'Categoria da CNH (D ou E) *',
                'Validade da CNH (dd/mm/aaaa) *',
                'Validade do curso de transporte escolar (dd/mm/aaaa) *',
              ]);
              if (r == null || !context.mounted) return;
              DateTime? d(String s) {
                final p = s.split('/');
                return p.length == 3
                    ? DateTime.tryParse(
                        '${p[2]}-${p[1].padLeft(2, '0')}-${p[0].padLeft(2, '0')}',
                      )
                    : null;
              }

              final c = d(r[2]), cu = d(r[3]);
              if (c == null || cu == null) {
                _avisar(context, 'Datas no formato dd/mm/aaaa');
                return;
              }
              final erro = n.salvarMotorista(
                Motorista(
                  id: 'mot-${e.motoristas.length + 1}',
                  nome: r[0],
                  categoriaCnh: r[1].toUpperCase(),
                  validadeCnh: c,
                  validadeCurso: cu,
                ),
              );
              if (erro != null) _avisar(context, erro);
            },
            child: const Text('Incluir'),
          ),
        ),
        for (final m in e.motoristas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.badge_rounded,
              color:
                  m.validadeCnh.isBefore(hoje) || m.validadeCurso.isBefore(hoje)
                  ? CorGestao.danger
                  : null,
            ),
            title: Text(m.nome),
            subtitle: Text(
              'CNH ${m.categoriaCnh}: ${venc(m.validadeCnh)} · curso de transporte escolar: ${venc(m.validadeCurso)}',
            ),
          ),
      ],
    );
  }
}

class _MapaVivo extends ConsumerWidget {
  const _MapaVivo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(transporteProvider);
    final n = ref.read(transporteProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('GPS: envio a cada ${e.intervaloGps} s'),
            IconButton(
              tooltip: 'Menos',
              onPressed: () => n.intervalo(e.intervaloGps - 5),
              icon: const Icon(Icons.remove_rounded),
            ),
            IconButton(
              tooltip: 'Mais',
              onPressed: () => n.intervalo(e.intervaloGps + 5),
              icon: const Icon(Icons.add_rounded),
            ),
            OutlinedButton(
              onPressed: () {
                // simula o próximo envio dos aparelhos: cada veículo anda um pouco
                for (final p in e.posicoes.values) {
                  if (p.status == StatusVeiculo.finalizado) continue;
                  n.receberPosicao(
                    p.patrimonio,
                    p.ponto.$1 + .0008,
                    p.ponto.$2 + .0006,
                    DateTime.now(),
                  );
                }
              },
              child: const Text('Simular envio do GPS'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 420,
            child: FlutterMap(
              options: const MapOptions(
                initialCenter: _centro,
                initialZoom: 14,
              ),
              children: [
                if (ref.watch(mostrarTilesProvider))
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'app.educain.gestao',
                  ),
                MarkerLayer(
                  markers: [
                    for (final p in e.posicoes.values)
                      Marker(
                        point: LatLng(p.ponto.$1, p.ponto.$2),
                        width: 34,
                        height: 34,
                        child: Tooltip(
                          message:
                              '${p.patrimonio} · ${p.status.rotulo} · ${p.em.hour.toString().padLeft(2, '0')}:${p.em.minute.toString().padLeft(2, '0')}',
                          child: Icon(
                            Icons.directions_bus_filled_rounded,
                            color: corStatusVeiculo(p.status),
                            size: 30,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            for (final s in StatusVeiculo.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.directions_bus_filled_rounded,
                    color: corStatusVeiculo(s),
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Text(s.rotulo, style: const TextStyle(fontSize: 12)),
                ],
              ),
          ],
        ),
        for (final p in e.posicoes.values)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.circle,
              size: 12,
              color: corStatusVeiculo(p.status),
            ),
            title: Text(
              '${p.patrimonio} · ${e.veiculo(p.patrimonio)?.placa ?? ''} · ${p.status.rotulo}',
            ),
            subtitle: Text(
              '${fmtDec(p.ponto.$1, 5)}, ${fmtDec(p.ponto.$2, 5)}',
            ),
          ),
      ],
    );
  }
}

class _Manutencao extends ConsumerWidget {
  const _Manutencao();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(transporteProvider);
    final n = ref.read(transporteProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloSecao(
          'Conserto e manutenção',
          acao: TextButton(
            onPressed: () async {
              final h = DateTime.now();
              final r = await _form(
                context,
                'Conserto/manutenção',
                const [
                  'Patrimônio *',
                  'Nº controle interno *',
                  'Valor (R\$) *',
                  'Elemento (serviço/peça)',
                  'Ficha financeira',
                  'Fornecedor',
                  'Nº do empenho',
                  'Verba',
                  'Situação',
                ],
                iniciais: const ['PAT-0101'],
              );
              if (r == null || !context.mounted) return;
              final erro = n.manutencao(
                ManutencaoVeiculo(
                  patrimonio: r[0],
                  controle: r[1],
                  valor: double.tryParse(r[2].replaceAll(',', '.')) ?? 0,
                  elemento: r[3],
                  ficha: r[4],
                  fornecedor: r[5],
                  mes: h.month,
                  ano: h.year,
                  empenho: r[6],
                  dataEmpenho: h,
                  verba: r[7],
                  situacao: r[8],
                ),
              );
              if (erro != null) _avisar(context, erro);
            },
            child: const Text('Incluir'),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Gastos com conserto e manutenção',
                const [
                  'Mês/ano',
                  'Patrimônio',
                  'Controle',
                  'Elemento',
                  'Ficha',
                  'Fornecedor',
                  'Empenho',
                  'Data empenho',
                  'Verba',
                  'Situação',
                  'Valor',
                ],
                [
                  for (final m in e.manutencoes)
                    [
                      '${m.mes}/${m.ano}',
                      m.patrimonio,
                      m.controle,
                      m.elemento,
                      m.ficha,
                      m.fornecedor,
                      m.empenho,
                      fmtData(m.dataEmpenho),
                      m.verba,
                      m.situacao,
                      fmtReais(m.valor, centavos: true),
                    ],
                ],
                excel: true,
                unidade: 'Transporte escolar',
              ),
              child: const Text('Relatório de gastos (Excel)'),
            ),
          ],
        ),
        for (final m in e.manutencoes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${m.patrimonio} · ${m.controle} · ${fmtReais(m.valor, centavos: true)}',
            ),
            subtitle: Text(
              '${m.elemento} · ${m.ficha} · ${m.fornecedor} · ${m.mes}/${m.ano} · ${m.empenho} de ${fmtData(m.dataEmpenho)} · ${m.verba} · ${m.situacao}',
            ),
          ),
        TituloSecao(
          'Requisições de abastecimento',
          acao: TextButton(
            onPressed: () async {
              final r = await _form(
                context,
                'Abastecimento',
                const [
                  'Patrimônio *',
                  'Motorista (id) *',
                  'Km atual *',
                  'Litros *',
                ],
                iniciais: ['PAT-0101', e.motoristas.firstOrNull?.id ?? ''],
              );
              if (r == null || !context.mounted) return;
              final erro = n.abastecer(
                Abastecimento(
                  patrimonio: r[0],
                  motoristaId: r[1],
                  kmAnterior: n.kmAnterior(r[0]),
                  kmAtual: int.tryParse(r[2]) ?? 0,
                  litros: double.tryParse(r[3].replaceAll(',', '.')) ?? 0,
                  em: DateTime.now(),
                ),
              );
              if (erro != null) _avisar(context, erro);
            },
            child: const Text('Incluir'),
          ),
        ),
        if (e.abastecimentos.isEmpty)
          const Text('Nenhum abastecimento registrado.'),
        for (final a in e.abastecimentos)
          Text(
            '${fmtData(a.em)} · ${a.patrimonio} · ${e.motoristas.where((m) => m.id == a.motoristaId).firstOrNull?.nome ?? a.motoristaId} · km ${a.kmAnterior} → ${a.kmAtual} · ${fmtDec(a.litros)} L',
          ),
      ],
    );
  }
}

class _Relatorios extends ConsumerWidget {
  const _Relatorios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(transporteProvider);
    final alunos = ref.watch(alunosRedeProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final turmas = ref.watch(turmasProvider);
    String escola(String id) => escolaPorId(escolas, id)?.nome ?? id;
    final transportados = [
      for (final a in alunos)
        if (e.viagemDoAluno(a.id) != null) a,
    ];
    bool propria(AlunoEscolar a) =>
        e.veiculo(e.viagemDoAluno(a.id)!.patrimonio)?.frotaPropria ?? false;
    final semVeiculo = [
      for (final a in alunos)
        if (a.usaTransporte && e.viagemDoAluno(a.id) == null) a,
    ];
    // na viagem, mas fora da lista de alunos matriculados (transferido, evadido)
    final semMatricula = [
      for (final v in e.viagens)
        for (final id in v.alunos)
          if (!alunos.any((a) => a.id == id)) (id, v),
    ];
    void tabela(String t, List<AlunoEscolar> l) => exportarTabela(
      t,
      const ['Aluno', 'Unidade', 'Viagem', 'Veículo'],
      [
        for (final a in l)
          [
            a.nome,
            escola(a.escolaId),
            e.viagemDoAluno(a.id)?.id ?? '—',
            e.viagemDoAluno(a.id)?.patrimonio ?? '—',
          ],
      ],
      excel: false,
      unidade: 'Transporte escolar',
    );
    // (rota, escola, etapa) → alunos (973)
    final porRota = <(String, String, String), int>{};
    for (final v in e.viagens) {
      for (final id in v.alunos) {
        final a = alunos.where((x) => x.id == id).firstOrNull;
        if (a == null) continue;
        final k = (
          v.rota,
          a.escolaId,
          turmas.where((t) => t.id == a.turmaId).firstOrNull?.etapa.curto ??
              '—',
        );
        porRota[k] = (porRota[k] ?? 0) + 1;
      }
    }
    final porEscola = <String, (int, int)>{};
    for (final a in transportados) {
      final x = porEscola[a.escolaId] ?? (0, 0);
      porEscola[a.escolaId] = propria(a) ? (x.$1 + 1, x.$2) : (x.$1, x.$2 + 1);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GradeGestao(
          larguraCard: 220,
          children: [
            IndicadorGestao(
              rotulo: 'Frota própria',
              valor: transportados.where(propria).length.toDouble(),
              icone: Icons.directions_bus_rounded,
            ),
            IndicadorGestao(
              rotulo: 'Frota terceirizada',
              valor: transportados.where((a) => !propria(a)).length.toDouble(),
              icone: Icons.airport_shuttle_rounded,
            ),
            IndicadorGestao(
              rotulo: 'Sem veículo definido',
              valor: semVeiculo.length.toDouble(),
              icone: Icons.help_outline_rounded,
              cor: CorGestao.warning,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => tabela(
                'Alunos transportados — frota própria',
                transportados.where(propria).toList(),
              ),
              child: const Text('Frota própria'),
            ),
            OutlinedButton(
              onPressed: () => tabela(
                'Alunos transportados — frota terceirizada',
                transportados.where((a) => !propria(a)).toList(),
              ),
              child: const Text('Frota terceirizada'),
            ),
            OutlinedButton(
              onPressed: () => tabela(
                'Alunos que usam transporte sem veículo definido',
                semVeiculo,
              ),
              child: const Text('Sem veículo'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Atendidos no veículo sem matrícula ativa',
                const ['Aluno (código)', 'Viagem', 'Veículo'],
                [
                  for (final (id, v) in semMatricula) [id, v.id, v.patrimonio],
                ],
                excel: false,
                unidade: 'Transporte escolar',
              ),
              child: const Text('Sem matrícula ativa'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Alunos transportados por rota, escola, etapa e localização',
                const ['Rota', 'Escola', 'Etapa', 'Urbana/Rural', 'Alunos'],
                [
                  for (final MapEntry(key: (rota, esc, etapa), value: q)
                      in porRota.entries)
                    [
                      rota,
                      escola(esc),
                      etapa,
                      (escolaPorId(escolas, esc)?.zonaRural ?? false)
                          ? 'Rural'
                          : 'Urbana',
                      '$q',
                    ],
                ],
                excel: true,
                unidade: 'Transporte escolar',
              ),
              child: const Text('Por rota, escola e etapa'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Custos da frota — ${DateTime.now().month}/${DateTime.now().year}',
                const [
                  'Patrimônio',
                  'Modelo',
                  'Placa',
                  'RENAVAM',
                  'Cor',
                  'Combustível',
                  'Capacidade',
                  'Verba',
                  'Manutenção no mês',
                ],
                [
                  for (final v in e.veiculos)
                    [
                      v.patrimonio,
                      v.modelo,
                      v.placa,
                      v.renavam,
                      v.cor,
                      v.combustivel,
                      '${v.capacidade}',
                      v.verba,
                      fmtReais(
                        e.manutencoes
                            .where(
                              (m) =>
                                  m.patrimonio == v.patrimonio &&
                                  m.mes == DateTime.now().month &&
                                  m.ano == DateTime.now().year,
                            )
                            .fold(0.0, (s, m) => s + m.valor),
                        centavos: true,
                      ),
                    ],
                ],
                excel: true,
                unidade: 'Transporte escolar',
              ),
              child: const Text('Custos do mês'),
            ),
          ],
        ),
        TituloSecao('Por unidade escolar'),
        for (final MapEntry(key: k, value: v) in porEscola.entries)
          Text('${escola(k)}: ${v.$1} frota própria · ${v.$2} terceirizada'),
      ],
    );
  }
}
