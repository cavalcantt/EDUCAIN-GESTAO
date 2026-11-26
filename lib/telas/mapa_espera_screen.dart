import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/indicacoes_gestao.dart' show coordenadasEscolas;
import '../dados/vagas_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

/// Desligável nos testes (sem rede pra baixar o mapa).
final mostrarTilesProvider = Provider<bool>((ref) => true);

/// Centro de Guararapes/SP.
const _guararapes = LatLng(-21.2556, -50.6450);

/// Mapa da lista de espera (itens 544 a 581). Base: OpenStreetMap.
class MapaEsperaScreen extends ConsumerStatefulWidget {
  const MapaEsperaScreen({super.key});

  @override
  ConsumerState<MapaEsperaScreen> createState() => _MapaState();
}

class _MapaState extends ConsumerState<MapaEsperaScreen> {
  String? _serie;
  String? _escola;
  String? _aluno;
  String? _escolaSel;

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(listaEsperaProvider);
    final crit = ref.watch(criteriosVagaProvider);
    final todasEscolas = ref.watch(escolasRedeProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final ano = ref.watch(hojeGestaoProvider).year;

    // séries que cada unidade atende: turmas ativas do ano, regulares e
    // multisseriadas (itens 561 e 562)
    final seriesDa = <String, Set<String>>{};
    for (final t in turmas) {
      if (t.anoLetivo != ano || !t.autorizada) continue;
      seriesDa.putIfAbsent(t.escolaId, () => {}).addAll({
        t.serie,
        ...t.seriesMulti,
      });
    }

    // crianças fora da escola com indicação ativa, uma por registro (555 a
    // 557), com as indicações que passam nos filtros
    final alunos = <(InscricaoEspera, List<EscolhaEscola>)>[];
    for (final i in lista) {
      if (!i.validada || (_serie != null && i.serie != _serie)) continue;
      final ind = [
        for (final e in i.escolhas)
          if (e.situacao.ativa && (_escola == null || e.escolaId == _escola)) e,
      ];
      if (ind.isNotEmpty) alunos.add((i, ind));
    }
    final escolas = [
      for (final e in todasEscolas)
        if (coordenadasEscolas.containsKey(e.id) &&
            (seriesDa[e.id]?.isNotEmpty ?? false) &&
            (_serie == null || seriesDa[e.id]!.contains(_serie)) &&
            (_escola == null || e.id == _escola))
          e,
    ];
    final comCoord = [
      for (final a in alunos)
        if (a.$1.coordenada != null) a,
    ];
    final semCoord = [
      for (final a in alunos)
        if (a.$1.coordenada == null) a,
    ];
    final nIndicacoes = alunos.fold(0, (s, a) => s + a.$2.length);
    final selecionado = alunos.where((a) => a.$1.id == _aluno).firstOrNull;
    final indicadas = {
      for (final e in selecionado?.$2 ?? const <EscolhaEscola>[]) e.escolaId,
    };
    final series = {for (final i in lista) i.serie}.toList()..sort();

    Widget indicador(String r, int n, IconData ic) => SizedBox(
      width: 170,
      child: CardGestao(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(ic, color: CorGestao.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$n',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    r,
                    style: const TextStyle(
                      fontSize: 12,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final mapa = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 460,
        child: FlutterMap(
          options: const MapOptions(
            initialCenter: _guararapes,
            initialZoom: 14,
          ),
          children: [
            if (ref.watch(mostrarTilesProvider))
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.educain.gestao',
              ),
            MarkerLayer(
              markers: [
                for (final e in escolas)
                  Marker(
                    point: LatLng(
                      coordenadasEscolas[e.id]!.$1,
                      coordenadasEscolas[e.id]!.$2,
                    ),
                    width: 40,
                    height: 40,
                    child: Tooltip(
                      message: e.nome,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _escolaSel = e.id;
                          _aluno = null;
                        }),
                        child: Icon(
                          Icons.school_rounded,
                          size: 34,
                          color: indicadas.contains(e.id)
                              ? CorGestao.danger
                              : CorGestao.primary,
                        ),
                      ),
                    ),
                  ),
                for (final (i, _) in comCoord)
                  Marker(
                    point: LatLng(i.coordenada!.$1, i.coordenada!.$2),
                    width: 30,
                    height: 30,
                    child: Tooltip(
                      message: i.nome,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _aluno = i.id;
                          _escolaSel = null;
                        }),
                        child: Container(
                          decoration: BoxDecoration(
                            color: i.id == _aluno
                                ? CorGestao.success
                                : CorGestao.laranja,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.child_care_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© colaboradores do OpenStreetMap'),
              ],
            ),
          ],
        ),
      ),
    );

    Widget? painel;
    if (selecionado != null) {
      final (i, ind) = selecionado;
      painel = CardGestao(
        icone: Icons.child_care_rounded,
        corIcone: CorGestao.success,
        titulo: i.nome,
        subtitulo: 'Protocolo ${i.protocolo} · mãe: ${i.mae}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${i.logradouro}, ${i.numero} — ${i.bairro}'),
            const SizedBox(height: 6),
            for (final e in ind)
              Text(
                '• ${escolaPorId(todasEscolas, e.escolaId)?.nome} · ${i.serie} · inscrição ${fmtData(i.solicitadaEm)}'
                '${i.criterios.isEmpty ? '' : ' · ${[for (final c in crit)
                        if (i.criterios.contains(c.id)) c.nome].join(', ')}'}',
              ),
          ],
        ),
      );
    } else if (_escolaSel != null) {
      final e = escolaPorId(todasEscolas, _escolaSel!);
      final rel = [
        for (final a in alunos)
          if (a.$2.any((x) => x.escolaId == _escolaSel)) a,
      ];
      painel = CardGestao(
        icone: Icons.school_rounded,
        titulo: e?.nome ?? '',
        subtitulo:
            '${e?.endereco ?? ''} — ${e?.bairro ?? ''} · '
            '${coordenadasEscolas[_escolaSel]!.$1.toStringAsFixed(5)}, '
            '${coordenadasEscolas[_escolaSel]!.$2.toStringAsFixed(5)}',
        child: Text(
          '${rel.length} criança(s) · ${rel.fold(0, (s, a) => s + a.$2.where((x) => x.escolaId == _escolaSel).length)} indicação(ões) · '
          'séries: ${{for (final a in rel) a.$1.serie}.join(', ')}',
        ),
      );
    }

    return PaginaGestao(
      titulo: 'Mapa da lista de espera',
      subtitulo: 'Crianças aguardando vaga e as unidades indicadas',
      voltar: true,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _serie,
                decoration: const InputDecoration(labelText: 'Série'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final s in series)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _serie = v),
              ),
            ),
            SizedBox(
              width: 340,
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _escola,
                decoration: const InputDecoration(labelText: 'Unidade'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final e in todasEscolas)
                    if (seriesDa.containsKey(e.id))
                      DropdownMenuItem(
                        value: e.id,
                        child: Text(e.nome, overflow: TextOverflow.ellipsis),
                      ),
                ],
                onChanged: (v) => setState(() => _escola = v),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _serie = null;
                _escola = null;
                _aluno = null;
                _escolaSel = null;
              }),
              icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
              label: const Text('Limpar filtros'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            indicador('Crianças', alunos.length, Icons.child_care_rounded),
            indicador('Indicações', nIndicacoes, Icons.how_to_vote_rounded),
            indicador('Unidades', escolas.length, Icons.school_rounded),
            indicador(
              'Sem coordenadas',
              semCoord.length,
              Icons.location_off_rounded,
            ),
          ],
        ),
        const SizedBox(height: 12),
        mapa,
        const SizedBox(height: 8),
        const Wrap(
          spacing: 16,
          children: [
            Text('● criança  ', style: TextStyle(color: CorGestao.laranja)),
            Text('● selecionada  ', style: TextStyle(color: CorGestao.success)),
            Text('■ unidade  ', style: TextStyle(color: CorGestao.primary)),
            Text(
              '■ unidade indicada pela criança',
              style: TextStyle(color: CorGestao.danger),
            ),
          ],
        ),
        if (painel != null) ...[const SizedBox(height: 12), painel],
        TituloSecao('Alunos sem coordenadas (${semCoord.length})'),
        CardGestao(
          child: semCoord.isEmpty
              ? const Text('Todos com endereço no mapa.')
              : Column(
                  children: [
                    for (final (i, _) in semCoord)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(i.nome),
                        subtitle: Text(i.serie),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}
