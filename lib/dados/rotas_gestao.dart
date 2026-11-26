import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'indicacoes_gestao.dart';
import 'modelos_gestao.dart';

// Rota e distância do aluno até a escola (TR do PE 056/2026, itens 191,
// 192, 196 e 197). O traçado vem do OSRM dos servidores da FOSSGIS
// (routing.openstreetmap.de, perfis a pé e de carro, dados do
// OpenStreetMap); sem resposta, a estimativa usa a linha reta com fator de
// sinuosidade urbana de 1,3 e velocidades médias de 5 km/h a pé e
// 30 km/h de carro.

enum ModoRota {
  pe('A pé', 'routed-foot', 5),
  carro('Veículo', 'routed-car', 30);

  const ModoRota(this.rotulo, this.servidor, this.kmh);
  final String rotulo;
  final String servidor;
  final double kmh;
}

class Rota {
  const Rota({
    required this.km,
    required this.minutos,
    required this.pontos,
    this.estimada = false,
  });
  final double km;
  final double minutos;

  /// (lat, lon) do percurso.
  final List<(double, double)> pontos;

  /// true quando não veio do roteador (linha reta corrigida).
  final bool estimada;
}

Rota rotaEstimada((double, double) a, (double, double) b, ModoRota m) {
  final km = distanciaKm(a, b) * 1.3;
  return Rota(km: km, minutos: km / m.kmh * 60, pontos: [a, b], estimada: true);
}

Future<Rota> buscarRotaOsrm(
  (double, double) a,
  (double, double) b,
  ModoRota m,
) async {
  try {
    final r = await http
        .get(
          Uri.parse(
            'https://routing.openstreetmap.de/${m.servidor}/route/v1/driving/'
            '${a.$2},${a.$1};${b.$2},${b.$1}?overview=full&geometries=geojson',
          ),
        )
        .timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return rotaEstimada(a, b, m);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final rota = (j['routes'] as List).first as Map<String, dynamic>;
    final coords = (rota['geometry'] as Map)['coordinates'] as List;
    return Rota(
      km: (rota['distance'] as num) / 1000,
      minutos: (rota['duration'] as num) / 60,
      pontos: [
        for (final c in coords.cast<List>())
          ((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ],
    );
  } catch (_) {
    return rotaEstimada(a, b, m);
  }
}

final buscarRotaProvider =
    Provider<
      Future<Rota> Function((double, double), (double, double), ModoRota)
    >((ref) => buscarRotaOsrm);

/// Escolas ordenadas pela distância em linha reta a um ponto (196, 197).
List<(EscolaMunicipal, double)> escolasMaisProximas(
  (double, double) ponto,
  List<EscolaMunicipal> escolas,
) => [
  for (final e in escolas)
    if (coordenadasEscolas[e.id] case final c?) (e, distanciaKm(ponto, c)),
]..sort((x, y) => x.$2.compareTo(y.$2));
