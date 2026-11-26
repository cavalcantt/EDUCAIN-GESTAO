import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendario_gestao.dart';
import 'demo_gestao.dart' show alunosGeradosDemo;
import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Diário de classe online (TR do PE 056/2026, itens 179 a 242) e a
// supervisão do diário (itens 435 a 438).
//
// Base real das regras:
// • frequência mínima de 75% no ensino fundamental (LDB, art. 24, VI) e de
//   60% na educação infantil (LDB, art. 31, IV);
// • níveis de hipótese de escrita da psicogênese da língua escrita
//   (Ferreiro e Teberosky);
// • componentes do polivalente: BNCC;
// • média mínima pra aprovação: definida pelo regimento de cada rede —
//   5,0 aqui é EXEMPLO, editável.

const componentesPolivalente = [
  'Língua Portuguesa',
  'Matemática',
  'Ciências',
  'História',
  'Geografia',
  'Arte',
  'Educação Física',
];

/// Média mínima de aprovação (regimento da rede; valor de exemplo).
final mediaMinimaProvider = Provider<double>((ref) => 5.0);

double frequenciaMinima(TurmaEscolar t) => t.etapa.infantil ? 60 : 75;

enum TipoAvaliacao {
  calculada('Calculada (média ponderada)'),
  somada('Somada (pontos extras)');

  const TipoAvaliacao(this.rotulo);
  final String rotulo;
}

class AvaliacaoDiario {
  const AvaliacaoDiario({
    required this.id,
    required this.turmaId,
    required this.disciplina,
    required this.bimestre,
    required this.sigla,
    required this.nome,
    required this.tipo,
    required this.peso,
  });
  final String id;
  final String turmaId;
  final String disciplina;
  final int bimestre;
  final String sigla;
  final String nome;
  final TipoAvaliacao tipo;
  final double peso;
}

enum RendimentoFinal {
  promovido('Promovido'),
  retidoFrequencia('Retido por frequência'),
  retidoRendimento('Retido por rendimento');

  const RendimentoFinal(this.rotulo);
  final String rotulo;
}

/// Ata do conselho e aulas da disciplina no bimestre (itens 221 e 222).
class FechamentoBimestre {
  const FechamentoBimestre({
    this.aulasDadas = 0,
    this.aulasPrevistas = 0,
    this.desempenho = '',
    this.causas = '',
    this.proposta = '',
    this.observacao = '',
    this.digitadoEm,
  });
  final int aulasDadas;
  final int aulasPrevistas;
  final String desempenho;
  final String causas;
  final String proposta;
  final String observacao;
  final DateTime? digitadoEm;
}

enum TipoOcorrencia { pedagogica, disciplinar, saude, outra }

extension RotuloOcorrencia on TipoOcorrencia {
  String get rotulo => switch (this) {
    TipoOcorrencia.pedagogica => 'Pedagógica',
    TipoOcorrencia.disciplinar => 'Disciplinar',
    TipoOcorrencia.saude => 'Saúde',
    TipoOcorrencia.outra => 'Outra',
  };
}

class Ocorrencia {
  const Ocorrencia({
    required this.id,
    required this.alunoId,
    required this.turmaId,
    required this.data,
    required this.tipo,
    required this.descricao,
  });
  final String id;
  final String alunoId;
  final String turmaId;
  final DateTime data;
  final TipoOcorrencia tipo;
  final String descricao;
}

class AtividadeDiario {
  const AtividadeDiario({
    required this.id,
    required this.turmaId,
    required this.data,
    required this.disciplina,
    required this.descricao,
    this.habilidades = '',
  });
  final String id;
  final String turmaId;
  final DateTime data;
  final String disciplina;
  final String descricao;

  /// Códigos da BNCC (EF05LP01…).
  final String habilidades;
}

class ReuniaoPais {
  const ReuniaoPais({
    required this.id,
    required this.turmaId,
    required this.data,
    required this.pauta,
    required this.presentes,
  });
  final String id;
  final String turmaId;
  final DateTime data;
  final String pauta;

  /// Alunos cujos responsáveis compareceram.
  final Set<String> presentes;
}

class Medida {
  const Medida({
    required this.alunoId,
    required this.data,
    required this.pesoKg,
    required this.alturaM,
  });
  final String alunoId;
  final DateTime data;
  final double pesoKg;
  final double alturaM;
  double get imc => pesoKg / (alturaM * alturaM);
}

/// Psicogênese da língua escrita (Ferreiro e Teberosky).
enum HipoteseEscrita {
  preSilabico('Pré-silábico'),
  silabicoSemValor('Silábico sem valor sonoro'),
  silabicoComValor('Silábico com valor sonoro'),
  silabicoAlfabetico('Silábico-alfabético'),
  alfabetico('Alfabético');

  const HipoteseEscrita(this.rotulo);
  final String rotulo;
}

class ComentarioDiario {
  const ComentarioDiario({
    required this.autor,
    required this.texto,
    required this.em,
  });
  final String autor;
  final String texto;
  final DateTime em;
}

/// Situação do diário da turma num bimestre: comentários da gestão e
/// validação (itens 240, 241, 436 e 437).
class SituacaoDiario {
  const SituacaoDiario({
    this.comentarios = const [],
    this.validadoPor,
    this.validadoEm,
  });
  final List<ComentarioDiario> comentarios;
  final String? validadoPor;
  final DateTime? validadoEm;
  bool get validado => validadoEm != null;
}

class DiarioDados {
  const DiarioDados({
    this.faltas = const {},
    this.chamadas = const {},
    this.avaliacoes = const [],
    this.notas = const {},
    this.compensacoes = const {},
    this.fechamentos = const {},
    this.finais = const {},
    this.atividades = const [],
    this.ocorrencias = const [],
    this.reunioes = const [],
    this.medidas = const [],
    this.hipoteses = const {},
    this.situacoes = const {},
  });

  /// turma → dia (2026-03-02) → alunos que faltaram.
  final Map<String, Map<String, Set<String>>> faltas;

  /// turma → dias com chamada lançada.
  final Map<String, Set<String>> chamadas;
  final List<AvaliacaoDiario> avaliacoes;

  /// avaliação → aluno → nota.
  final Map<String, Map<String, double>> notas;

  /// 'turma|disciplina|bimestre|aluno' → faltas compensadas.
  final Map<String, int> compensacoes;

  /// 'turma|disciplina|bimestre' → aulas e ata do conselho.
  final Map<String, FechamentoBimestre> fechamentos;

  /// 'turma|aluno' → rendimento final.
  final Map<String, RendimentoFinal> finais;
  final List<AtividadeDiario> atividades;
  final List<Ocorrencia> ocorrencias;
  final List<ReuniaoPais> reunioes;
  final List<Medida> medidas;

  /// aluno → bimestre → hipótese.
  final Map<String, Map<int, HipoteseEscrita>> hipoteses;

  /// 'turma|bimestre' → comentários e validação.
  final Map<String, SituacaoDiario> situacoes;

  DiarioDados copiar({
    Map<String, Map<String, Set<String>>>? faltas,
    Map<String, Set<String>>? chamadas,
    List<AvaliacaoDiario>? avaliacoes,
    Map<String, Map<String, double>>? notas,
    Map<String, int>? compensacoes,
    Map<String, FechamentoBimestre>? fechamentos,
    Map<String, RendimentoFinal>? finais,
    List<AtividadeDiario>? atividades,
    List<Ocorrencia>? ocorrencias,
    List<ReuniaoPais>? reunioes,
    List<Medida>? medidas,
    Map<String, Map<int, HipoteseEscrita>>? hipoteses,
    Map<String, SituacaoDiario>? situacoes,
  }) => DiarioDados(
    faltas: faltas ?? this.faltas,
    chamadas: chamadas ?? this.chamadas,
    avaliacoes: avaliacoes ?? this.avaliacoes,
    notas: notas ?? this.notas,
    compensacoes: compensacoes ?? this.compensacoes,
    fechamentos: fechamentos ?? this.fechamentos,
    finais: finais ?? this.finais,
    atividades: atividades ?? this.atividades,
    ocorrencias: ocorrencias ?? this.ocorrencias,
    reunioes: reunioes ?? this.reunioes,
    medidas: medidas ?? this.medidas,
    hipoteses: hipoteses ?? this.hipoteses,
    situacoes: situacoes ?? this.situacoes,
  );
}

// ── cálculos ─────────────────────────────────────────────────────────────

/// Dias letivos da turma até [ate], pelo calendário da escola (ou o modelo
/// da rede quando a escola não tem).
List<DateTime> diasLetivosDaTurma(
  TurmaEscolar t,
  List<CalendarioEscolar> calendarios,
  Map<String, LegendaCalendario> legendas,
  DateTime ate,
) {
  final cal =
      calendarios
          .where((c) => c.escolaId == t.escolaId && c.ano == t.anoLetivo)
          .firstOrNull ??
      calendarioModelo(id: 'modelo', escolaId: t.escolaId, ano: t.anoLetivo);
  return [
    for (
      var d = DateTime(t.anoLetivo);
      !d.isAfter(ate) && d.year == t.anoLetivo;
      d = d.add(const Duration(days: 1))
    )
      if (legendas[cal.dias[diaIso(d)]]?.letivo ?? false) soDia(d),
  ];
}

int? bimestreDaData(CalendarioEscolar c, DateTime d) {
  for (final (i, b) in c.bimestres.indexed) {
    if (b.contem(d)) return i + 1;
  }
  return null;
}

/// Faltas do aluno na turma num intervalo (consolidação mensal/bimestral,
/// item 217).
int faltasNoPeriodo(
  DiarioDados d,
  String turmaId,
  String alunoId,
  DateTime de,
  DateTime ate,
) {
  var n = 0;
  for (final MapEntry(key: dia, value: ausentes)
      in (d.faltas[turmaId] ?? const {}).entries) {
    final x = DateTime.parse(dia);
    if (!x.isBefore(de) && !x.isAfter(ate) && ausentes.contains(alunoId)) n++;
  }
  return n;
}

/// Média do bimestre: média ponderada das "calculadas" + soma das
/// "somadas", até 10 (item 219 e 224).
double? mediaBimestre(
  DiarioDados d,
  String turmaId,
  String disciplina,
  int bimestre,
  String alunoId,
) {
  final avs = d.avaliacoes.where(
    (a) =>
        a.turmaId == turmaId &&
        a.disciplina == disciplina &&
        a.bimestre == bimestre,
  );
  var soma = 0.0, pesos = 0.0, extra = 0.0;
  var alguma = false;
  for (final a in avs) {
    final n = d.notas[a.id]?[alunoId];
    if (n == null) continue;
    alguma = true;
    if (a.tipo == TipoAvaliacao.calculada) {
      soma += n * a.peso;
      pesos += a.peso;
    } else {
      extra += n;
    }
  }
  if (!alguma) return null;
  return math.min(10, (pesos == 0 ? 0 : soma / pesos) + extra);
}

/// Sugestão do rendimento final (item 223): frequência abaixo do mínimo
/// legal retém por frequência; média anual abaixo da mínima, por rendimento.
RendimentoFinal sugestaoFinal({
  required double frequencia,
  required double minimoFrequencia,
  required double? mediaAnual,
  required double mediaMinima,
}) {
  if (frequencia < minimoFrequencia) return RendimentoFinal.retidoFrequencia;
  if (mediaAnual != null && mediaAnual < mediaMinima) {
    return RendimentoFinal.retidoRendimento;
  }
  return RendimentoFinal.promovido;
}

/// Prazo de digitação do bimestre: 10 dias depois do fim (exemplo da rede).
DateTime prazoDigitacao(CalendarioEscolar c, int bimestre) =>
    c.bimestres[bimestre - 1].fim.add(const Duration(days: 10));

// ── exemplos ─────────────────────────────────────────────────────────────

/// 5º ano A da esc-01 (Prof.ª Juliana Prado): chamada de fevereiro até
/// hoje com ~5% de faltas, duas avaliações de Português e Matemática por
/// bimestre já encerrado, ocorrência, reunião de pais e medidas.
DiarioDados diarioDemo(DateTime hoje) {
  const turma = 't-01-5a';
  final r = math.Random(55);
  final cal = calendarioModelo(id: 'm', escolaId: 'esc-01');
  final legendas = {for (final l in legendasPadrao) l.id: l};
  final alunos = ['al-1', 'al-3', for (final a in alunosGeradosDemo) a.id];
  final faltas = <String, Set<String>>{};
  final chamadas = <String>{};
  for (
    var d = DateTime(2026, 2, 2);
    !d.isAfter(hoje) && d.year == 2026;
    d = d.add(const Duration(days: 1))
  ) {
    if (!(legendas[cal.dias[diaIso(d)]]?.letivo ?? false)) continue;
    final k = diaIso(d);
    chamadas.add(k);
    faltas[k] = {
      for (final a in alunos)
        if (r.nextDouble() < (a == 'al-5a-12' ? .3 : .045)) a,
    };
  }
  final avaliacoes = <AvaliacaoDiario>[];
  final notas = <String, Map<String, double>>{};
  for (var b = 1; b <= 4; b++) {
    if (cal.bimestres[b - 1].fim.isAfter(hoje)) break;
    for (final disc in ['Língua Portuguesa', 'Matemática']) {
      for (final (sigla, nome, tipo, peso) in const [
        ('P1', 'Prova bimestral', TipoAvaliacao.calculada, 2.0),
        ('T1', 'Trabalho em grupo', TipoAvaliacao.calculada, 1.0),
        ('PE', 'Participação', TipoAvaliacao.somada, 0.0),
      ]) {
        final id = 'av-$b-${disc.substring(0, 3)}-$sigla';
        avaliacoes.add(
          AvaliacaoDiario(
            id: id,
            turmaId: turma,
            disciplina: disc,
            bimestre: b,
            sigla: sigla,
            nome: nome,
            tipo: tipo,
            peso: peso,
          ),
        );
        notas[id] = {
          for (final a in alunos)
            a: tipo == TipoAvaliacao.somada
                ? (r.nextInt(6) / 10)
                : ((40 + r.nextInt(61)) / 10),
        };
      }
    }
  }
  return DiarioDados(
    faltas: {turma: faltas},
    chamadas: {turma: chamadas},
    avaliacoes: avaliacoes,
    notas: notas,
    fechamentos: {
      '$turma|Língua Portuguesa|1': FechamentoBimestre(
        aulasDadas: 48,
        aulasPrevistas: 50,
        desempenho:
            'Turma avançou na produção de textos; leitura fluente na maioria.',
        causas:
            'Faltas frequentes de dois alunos; dificuldade de interpretação.',
        proposta: 'Reforço no contraturno e leitura compartilhada semanal.',
        digitadoEm: DateTime(2026, 4, 24),
      ),
    },
    atividades: [
      AtividadeDiario(
        id: 'at-1',
        turmaId: turma,
        data: DateTime(2026, 10, 26),
        disciplina: 'Língua Portuguesa',
        descricao: 'Leitura e interpretação de crônica; reescrita do final.',
        habilidades: 'EF05LP02, EF05LP09',
      ),
      AtividadeDiario(
        id: 'at-2',
        turmaId: turma,
        data: DateTime(2026, 10, 27),
        disciplina: 'Matemática',
        descricao: 'Frações equivalentes com material concreto.',
        habilidades: 'EF05MA04',
      ),
    ],
    ocorrencias: [
      Ocorrencia(
        id: 'oc-1',
        alunoId: 'al-5a-12',
        turmaId: turma,
        data: DateTime(2026, 9, 15),
        tipo: TipoOcorrencia.pedagogica,
        descricao: 'Faltas recorrentes; família contatada para busca ativa.',
      ),
    ],
    reunioes: [
      ReuniaoPais(
        id: 'rp-1',
        turmaId: turma,
        data: DateTime(2026, 4, 28),
        pauta: 'Resultados do 1º bimestre',
        presentes: {for (final a in alunos.take(19)) a},
      ),
    ],
    medidas: [
      for (final (i, a) in alunos.take(8).indexed)
        Medida(
          alunoId: a,
          data: DateTime(2026, 3, 10),
          pesoKg: 30 + i * 1.7,
          alturaM: 1.36 + i * .015,
        ),
    ],
    situacoes: {
      '$turma|1': SituacaoDiario(
        comentarios: [
          ComentarioDiario(
            autor: 'Coordenação pedagógica',
            texto: 'Lançamentos completos. Atenção às faltas do Gael.',
            em: DateTime(2026, 4, 30),
          ),
        ],
        validadoPor: 'Coordenação pedagógica',
        validadoEm: DateTime(2026, 4, 30),
      ),
    },
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class DiarioNotifier extends Notifier<DiarioDados> {
  @override
  DiarioDados build() => diarioDemo(ref.read(hojeGestaoProvider));

  String get _quem => ref.read(usuarioGestaoProvider).nome;

  /// Chamada do dia: [ausentes] faltaram, o resto presente (item 227).
  void chamada(String turmaId, DateTime dia, Set<String> ausentes) {
    final k = diaIso(dia);
    state = state.copiar(
      faltas: {
        ...state.faltas,
        turmaId: {...?state.faltas[turmaId], k: ausentes},
      },
      chamadas: {
        ...state.chamadas,
        turmaId: {...?state.chamadas[turmaId], k},
      },
    );
  }

  void novaAvaliacao(AvaliacaoDiario a) =>
      state = state.copiar(avaliacoes: [...state.avaliacoes, a]);

  void removerAvaliacao(String id) => state = state.copiar(
    avaliacoes: [
      for (final a in state.avaliacoes)
        if (a.id != id) a,
    ],
    notas: {...state.notas}..remove(id),
  );

  void nota(String avaliacaoId, String alunoId, double? n) {
    final m = {...?state.notas[avaliacaoId]};
    if (n == null) {
      m.remove(alunoId);
    } else {
      m[alunoId] = n.clamp(0, 10).toDouble();
    }
    state = state.copiar(notas: {...state.notas, avaliacaoId: m});
  }

  void compensar(String chave, int faltas) => state = state.copiar(
    compensacoes: {...state.compensacoes, chave: faltas},
  );

  void fechamento(String chave, FechamentoBimestre f) =>
      state = state.copiar(fechamentos: {...state.fechamentos, chave: f});

  void rendimentoFinal(String turmaId, String alunoId, RendimentoFinal r) =>
      state = state.copiar(finais: {...state.finais, '$turmaId|$alunoId': r});

  void atividade(AtividadeDiario a) =>
      state = state.copiar(atividades: [...state.atividades, a]);

  void ocorrencia(Ocorrencia o) =>
      state = state.copiar(ocorrencias: [...state.ocorrencias, o]);

  void reuniao(ReuniaoPais r) => state = state.copiar(
    reunioes: [
      for (final x in state.reunioes)
        if (x.id != r.id) x,
      r,
    ],
  );

  void medida(Medida m) => state = state.copiar(medidas: [...state.medidas, m]);

  void hipotese(String alunoId, int bimestre, HipoteseEscrita h) =>
      state = state.copiar(
        hipoteses: {
          ...state.hipoteses,
          alunoId: {...?state.hipoteses[alunoId], bimestre: h},
        },
      );

  void comentar(String turmaId, int bimestre, String texto) {
    final k = '$turmaId|$bimestre';
    final s = state.situacoes[k] ?? const SituacaoDiario();
    state = state.copiar(
      situacoes: {
        ...state.situacoes,
        k: SituacaoDiario(
          comentarios: [
            ...s.comentarios,
            ComentarioDiario(autor: _quem, texto: texto, em: DateTime.now()),
          ],
          validadoPor: s.validadoPor,
          validadoEm: s.validadoEm,
        ),
      },
    );
  }

  void validar(String turmaId, int bimestre, bool validado) {
    final k = '$turmaId|$bimestre';
    final s = state.situacoes[k] ?? const SituacaoDiario();
    state = state.copiar(
      situacoes: {
        ...state.situacoes,
        k: SituacaoDiario(
          comentarios: s.comentarios,
          validadoPor: validado ? _quem : null,
          validadoEm: validado ? DateTime.now() : null,
        ),
      },
    );
  }
}

final diarioProvider = NotifierProvider<DiarioNotifier, DiarioDados>(
  DiarioNotifier.new,
);

/// Turmas do professor logado (por ser regente), ou da unidade/rede pra
/// gestão (itens 179, 180 e 435).
final turmasDoDiarioProvider = Provider<List<TurmaEscolar>>((ref) {
  final u = ref.watch(usuarioGestaoProvider);
  final turmas = ref.watch(turmasProvider);
  if (u.ehProfessor) {
    return [
      for (final t in turmas)
        if (t.professorRegente == u.nome) t,
    ];
  }
  return turmas;
});
