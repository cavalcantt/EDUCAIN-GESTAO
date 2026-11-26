import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'demo_gestao.dart';
import 'estado_gestao.dart';
import 'modelos_gestao.dart';
import 'prontuario_gestao.dart';

// Indicação de alunos para outra unidade, inscrição de quem vem de fora da
// rede, matrícula antecipada e matrículas complementares (TR do PE
// 056/2026, itens 478, 480 e 504 a 512).

// ── coordenadas (OpenStreetMap / Nominatim, consultado em 01/11/2026) ────
//
// Precisão de logradouro: o ponto é o centro da rua, não o número. As
// unidades sem coordenada (esc-02, 05, 06, 08, 13 e 14) ficam assim de
// propósito: o OSM não achou a rua delas e não inventamos ponto.

const coordenadasEscolas = <String, (double, double)>{
  'esc-01': (-21.2500008, -50.6532985), // Av. Marechal Floriano
  'esc-03': (-21.2534469, -50.6366422), // R. João Batista Peres Marques
  'esc-04': (-21.2496945, -50.6596508),
  'esc-07': (-21.2432485, -50.6465333),
  'esc-09': (-21.2516831, -50.6427914),
  'esc-10': (-21.2508045, -50.6349523),
  'esc-11': (-21.2630643, -50.6561302),
  'esc-12': (-21.2432485, -50.6465333),
  'esc-15': (-21.2516831, -50.6427914),
  'esc-16': (-21.2637268, -50.6445401),
  'esc-17': (-21.2515398, -50.6380420),
};

const coordenadasRuas = <String, (double, double)>{
  'Avenida Marechal Floriano': (-21.2500008, -50.6532985),
  'Avenida Rio Branco': (-21.2564491, -50.6444823),
  'Avenida Tiradentes': (-21.2772373, -50.6505168),
  'Rua Campos Sales': (-21.2516831, -50.6427914),
  'Rua Duque de Caxias': (-21.2555553, -50.6450878),
  'Rua Marechal Deodoro': (-21.2528448, -50.6489493),
  'Rua Minas Gerais': (-21.2566460, -50.6502416),
  'Rua Rio de Janeiro': (-21.2561849, -50.6493012),
};

/// Onde o aluno mora: a geolocalização do prontuário, ou o centro da rua.
(double, double)? coordenadaDoAluno(AlunoEscolar a, ProntuarioAluno p) {
  if (p.latitude != null && p.longitude != null) {
    return (p.latitude!, p.longitude!);
  }
  final rua = a.endereco.split(',').first.trim();
  return coordenadasRuas[rua];
}

/// Distância em linha reta, em km (haversine).
double distanciaKm((double, double) a, (double, double) b) {
  const r = 6371.0;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(b.$1 - a.$1), dLon = rad(b.$2 - a.$2);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.$1)) *
          math.cos(rad(b.$1)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

// ── indicação (itens 504 a 511) ──────────────────────────────────────────

class Indicacao {
  const Indicacao({
    required this.id,
    required this.alunoId,
    required this.origemEscolaId,
    required this.origemTurmaId,
    required this.destinoEscolaId,
    required this.serieDestino,
    required this.anoLetivo,
    required this.criadaEm,
    this.irmaoId,
    this.matriculaId,
  });
  final String id;
  final String alunoId;
  final String origemEscolaId;
  final String origemTurmaId;
  final String destinoEscolaId;
  final String serieDestino;
  final int anoLetivo;
  final DateTime criadaEm;

  /// Irmão já matriculado na unidade de destino (item 506).
  final String? irmaoId;

  /// Preenchido quando a unidade de destino matricula (matrícula
  /// antecipada, item 480). Depois disso a indicação não muda mais.
  final String? matriculaId;

  bool get matriculado => matriculaId != null;

  Indicacao copiar({String? destinoEscolaId, String? matriculaId}) => Indicacao(
    id: id,
    alunoId: alunoId,
    origemEscolaId: origemEscolaId,
    origemTurmaId: origemTurmaId,
    destinoEscolaId: destinoEscolaId ?? this.destinoEscolaId,
    serieDestino: serieDestino,
    anoLetivo: anoLetivo,
    criadaEm: criadaEm,
    irmaoId: irmaoId,
    matriculaId: matriculaId ?? this.matriculaId,
  );
}

/// Próxima série (5º ano → 6º ano). Nula no fim de uma etapa sem
/// continuidade na rede.
String? proximaSerie(String serie) {
  const ordem = [
    'Berçário',
    'Maternal I',
    'Maternal II',
    'Pré I',
    'Pré II',
    '1º ano',
    '2º ano',
    '3º ano',
    '4º ano',
    '5º ano',
    '6º ano',
    '7º ano',
    '8º ano',
    '9º ano',
  ];
  final i = ordem.indexOf(serie);
  return i < 0 || i == ordem.length - 1 ? null : ordem[i + 1];
}

/// Exemplo: três alunos do 5º ano A da esc-01 já indicados para o 6º ano
/// da EMEB Adelmo Almeida (esc-03), que tem anos finais.
List<Indicacao> indicacoesDemo() => [
  for (final (i, a) in alunosGeradosDemo.take(3).indexed)
    Indicacao(
      id: 'ind-${i + 1}',
      alunoId: a.id,
      origemEscolaId: 'esc-01',
      origemTurmaId: 't-01-5a',
      destinoEscolaId: 'esc-03',
      serieDestino: '6º ano',
      anoLetivo: 2027,
      criadaEm: DateTime(2026, 10, 20 + i),
    ),
];

class IndicacoesNotifier extends Notifier<List<Indicacao>> {
  @override
  List<Indicacao> build() => indicacoesDemo();

  /// Indicação coletiva pra uma unidade (item 505). Quem já foi indicado e
  /// ainda não matriculou só troca de destino.
  int indicar({
    required List<String> alunos,
    required String destinoEscolaId,
    required int anoLetivo,
  }) {
    final rede = ref.read(alunosRedeProvider);
    final turmas = ref.read(turmasRedeProvider);
    final pront = ref.read(prontuariosProvider);
    var n = 0;
    final novo = [...state];
    for (final id in alunos) {
      final a = alunoPorId(rede, id);
      if (a == null) continue;
      final i = novo.indexWhere(
        (x) => x.alunoId == id && x.anoLetivo == anoLetivo,
      );
      if (i >= 0) {
        if (novo[i].matriculado) continue;
        novo[i] = novo[i].copiar(destinoEscolaId: destinoEscolaId);
        n++;
        continue;
      }
      final turma = turmaPorId(turmas, a.turmaId);
      final irmao = (pront[id]?.irmaos ?? const <String>{})
          .map((x) => alunoPorId(rede, x))
          .where((x) => x?.escolaId == destinoEscolaId)
          .firstOrNull;
      novo.add(
        Indicacao(
          id: 'ind-${DateTime.now().microsecondsSinceEpoch}-$n',
          alunoId: id,
          origemEscolaId: a.escolaId,
          origemTurmaId: a.turmaId,
          destinoEscolaId: destinoEscolaId,
          serieDestino:
              proximaSerie(turma?.serie ?? '') ?? (turma?.serie ?? ''),
          anoLetivo: anoLetivo,
          criadaEm: ref.read(hojeGestaoProvider),
          irmaoId: irmao?.id,
        ),
      );
      n++;
    }
    state = novo;
    return n;
  }

  /// Desfaz a indicação (antes da matrícula).
  void retirar(String id) => state = [
    for (final x in state)
      if (x.id != id || x.matriculado) x,
  ];

  /// Matrícula antecipada dos indicados na turma de destino (item 480).
  int matricular(List<String> indicacoes, String turmaId) {
    final turmas = ref.read(turmasRedeProvider.notifier);
    var feitas = 0;
    for (final id in indicacoes) {
      final ind = state.where((x) => x.id == id && !x.matriculado).firstOrNull;
      if (ind == null) continue;
      if (turmas.matriculaColetiva(
            alunos: [ind.alunoId],
            turmaDestinoId: turmaId,
          ) ==
          0) {
        continue;
      }
      final m = ref
          .read(matriculasRedeProvider)
          .lastWhere((x) => x.alunoId == ind.alunoId && x.turmaId == turmaId);
      state = [
        for (final x in state) x.id == id ? x.copiar(matriculaId: m.id) : x,
      ];
      feitas++;
    }
    return feitas;
  }
}

final indicacoesProvider =
    NotifierProvider<IndicacoesNotifier, List<Indicacao>>(
      IndicacoesNotifier.new,
    );

// ── inscrição de fora da rede (item 512) ─────────────────────────────────

class InscricaoForaRede {
  const InscricaoForaRede({
    required this.id,
    required this.nome,
    required this.sexo,
    required this.nascimento,
    required this.serie,
    required this.solicitadaEm,
    this.ra = '',
    this.mae = '',
    this.pai = '',
    this.cidade = 'Guararapes',
    this.uf = 'SP',
    this.logradouro = '',
    this.numero = '',
    this.complemento = '',
    this.bairro = '',
    this.observacao = '',
    this.telefone = '',
    this.destinoEscolaId,
  });
  final String id;
  final String ra;
  final String nome;
  final String sexo;
  final String nascimento;
  final String mae;
  final String pai;
  final String serie;
  final String cidade;
  final String uf;
  final String logradouro;
  final String numero;
  final String complemento;
  final String bairro;
  final String observacao;
  final String telefone;
  final DateTime solicitadaEm;
  final String? destinoEscolaId;
}

/// Exemplos: famílias que chegaram de outra cidade (nomes do Censo 2022,
/// ruas reais de Guararapes).
final inscricoesDemo = [
  InscricaoForaRede(
    id: 'fr-1',
    nome: 'Heitor Alves Pereira',
    sexo: 'Masculino',
    nascimento: '12/08/2015',
    mae: 'Juliana Alves Pereira',
    serie: '6º ano',
    cidade: 'Guararapes',
    logradouro: 'Rua Minas Gerais',
    numero: '233',
    bairro: 'Jardim Tiradentes',
    telefone: '(18) 99634-2017',
    observacao: 'Veio da rede estadual de Araçatuba.',
    solicitadaEm: DateTime(2026, 10, 14),
    destinoEscolaId: 'esc-03',
  ),
  InscricaoForaRede(
    id: 'fr-2',
    nome: 'Helena Costa Lima',
    sexo: 'Feminino',
    nascimento: '03/02/2021',
    mae: 'Fernanda Costa Lima',
    serie: 'Pré I',
    logradouro: 'Avenida Rio Branco',
    numero: '1180',
    bairro: 'Portal das Palmeiras',
    telefone: '(18) 99752-6643',
    solicitadaEm: DateTime(2026, 10, 27),
  ),
];

class InscricoesNotifier extends Notifier<List<InscricaoForaRede>> {
  @override
  List<InscricaoForaRede> build() => inscricoesDemo;

  void salvar(InscricaoForaRede i) => state = [...state, i];
}

final inscricoesForaRedeProvider =
    NotifierProvider<InscricoesNotifier, List<InscricaoForaRede>>(
      InscricoesNotifier.new,
    );

// ── matrículas complementares (item 478) ─────────────────────────────────

enum TipoComplementar {
  aee('Atendimento Educacional Especializado (AEE)'),
  recuperacao('Programa de Recuperação de Aprendizagem'),
  atividade('Atividade complementar');

  const TipoComplementar(this.rotulo);
  final String rotulo;
}

class MatriculaComplementar {
  const MatriculaComplementar({
    required this.id,
    required this.alunoId,
    required this.tipo,
    required this.turno,
    required this.descricao,
    required this.anoLetivo,
  });
  final String id;
  final String alunoId;
  final TipoComplementar tipo;
  final String turno;
  final String descricao;
  final int anoLetivo;
}

class ComplementaresNotifier extends Notifier<List<MatriculaComplementar>> {
  @override
  List<MatriculaComplementar> build() => const [
    // Enzo (TEA, turma da manhã) no AEE à tarde
    MatriculaComplementar(
      id: 'mc-1',
      alunoId: 'al-3',
      tipo: TipoComplementar.aee,
      turno: 'Tarde',
      descricao: 'Sala de recursos multifuncionais — 2 vezes por semana',
      anoLetivo: 2026,
    ),
  ];

  /// Pode ter várias, mas nunca no turno da turma regular (item 478).
  String? matricular(MatriculaComplementar m) {
    final a = alunoPorId(ref.read(alunosRedeProvider), m.alunoId);
    final principal = turmaPorId(
      ref.read(turmasRedeProvider),
      a?.turmaId ?? '',
    );
    if (principal != null && principal.turno == m.turno) {
      return 'O turno ${m.turno.toLowerCase()} é o da turma regular (${principal.nome})';
    }
    if (state.any(
      (x) =>
          x.alunoId == m.alunoId &&
          x.tipo == m.tipo &&
          x.turno == m.turno &&
          x.anoLetivo == m.anoLetivo,
    )) {
      return 'O aluno já tem ${m.tipo.rotulo} nesse turno';
    }
    state = [...state, m];
    return null;
  }

  void cancelar(String id) => state = [
    for (final x in state)
      if (x.id != id) x,
  ];
}

final complementaresProvider =
    NotifierProvider<ComplementaresNotifier, List<MatriculaComplementar>>(
      ComplementaresNotifier.new,
    );
