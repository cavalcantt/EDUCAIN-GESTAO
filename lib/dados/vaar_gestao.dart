import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// VAAR — Valor Aluno Ano Resultado (TR do PE 056/2026, itens 1488 a 1495):
// rendimento final por raça/cor e comparativo de Língua Portuguesa e
// Matemática, para acompanhar a redução de desigualdades exigida pelas
// condicionalidades do VAAR (Lei 14.113/2020, art. 14).
//
// Classificação: frequência abaixo de 75% retém (LDB, art. 24, VI); 1º e
// 2º anos ficam "em continuidade" porque os três anos iniciais são ciclo
// sequencial sem interrupção (Resolução CNE/CEB nº 7/2010, art. 30, §1º);
// séries em progressão continuada são escolha da rede; "promovido pelo
// conselho" exige deliberação registrada. Grupos de cor/raça do IBGE.

const gruposRaca = [
  'Branca',
  'Preta',
  'Parda',
  'Amarela',
  'Indígena',
  'Não declarada',
];

enum ResultadoVaar {
  promovido('Promovidos'),
  retidoFrequencia('Retidos por frequência'),
  retidoRendimento('Retidos por rendimento'),
  promovidoConselho('Promovidos pelo conselho'),
  continuidade('Em continuidade'),
  progressao('Em progressão continuada');

  const ResultadoVaar(this.rotulo);
  final String rotulo;
}

class ConfigVaar {
  const ConfigVaar({
    this.frequenciaMinima = 75,
    this.mediaMinima = 6,
    this.seriesContinuidade = const {'1º ano', '2º ano'},
    this.seriesProgressao = const {},
  });
  final double frequenciaMinima;
  final double mediaMinima;
  final Set<String> seriesContinuidade;
  final Set<String> seriesProgressao;

  ConfigVaar copiar({Set<String>? seriesProgressao}) => ConfigVaar(
    frequenciaMinima: frequenciaMinima,
    mediaMinima: mediaMinima,
    seriesContinuidade: seriesContinuidade,
    seriesProgressao: seriesProgressao ?? this.seriesProgressao,
  );
}

class EstadoVaar {
  const EstadoVaar({
    this.config = const ConfigVaar(),
    this.conselho = const {},
  });
  final ConfigVaar config;

  /// Alunos promovidos por deliberação do conselho de classe.
  final Set<String> conselho;

  EstadoVaar copiar({ConfigVaar? config, Set<String>? conselho}) => EstadoVaar(
    config: config ?? this.config,
    conselho: conselho ?? this.conselho,
  );
}

String grupoRaca(String corRaca) =>
    gruposRaca.contains(corRaca) ? corRaca : 'Não declarada';

/// Série do aluno pelo nome da turma ("5º ano A" → "5º ano").
String serieDaTurma(String nomeTurma) {
  final m = RegExp(r'^(\d+º ano)').firstMatch(nomeTurma);
  return m?.group(1) ?? nomeTurma;
}

ResultadoVaar classificar(AlunoEscolar a, String serie, EstadoVaar e) {
  final c = e.config;
  if (a.frequenciaPercent < c.frequenciaMinima) {
    return ResultadoVaar.retidoFrequencia;
  }
  if (c.seriesContinuidade.contains(serie)) return ResultadoVaar.continuidade;
  final media = a.mediaGeral;
  final abaixo = media != null && media < c.mediaMinima;
  if (c.seriesProgressao.contains(serie)) return ResultadoVaar.progressao;
  if (abaixo) {
    return e.conselho.contains(a.id)
        ? ResultadoVaar.promovidoConselho
        : ResultadoVaar.retidoRendimento;
  }
  return ResultadoVaar.promovido;
}

class LinhaVaar {
  const LinhaVaar(
    this.aluno,
    this.escolaId,
    this.serie,
    this.grupo,
    this.resultado,
  );
  final AlunoEscolar aluno;
  final String escolaId;
  final String serie;
  final String grupo;
  final ResultadoVaar resultado;
}

class VaarNotifier extends Notifier<EstadoVaar> {
  // exemplo: um aluno do 5º ano promovido pelo conselho
  @override
  EstadoVaar build() => const EstadoVaar(conselho: {'al-5a-12'});

  void progressao(String serie, bool v) {
    final s = {...state.config.seriesProgressao};
    v ? s.add(serie) : s.remove(serie);
    state = state.copiar(config: state.config.copiar(seriesProgressao: s));
  }

  void conselho(String alunoId, bool v) => state = state.copiar(
    conselho: v
        ? {...state.conselho, alunoId}
        : {
            for (final x in state.conselho)
              if (x != alunoId) x,
          },
  );
}

final vaarProvider = NotifierProvider<VaarNotifier, EstadoVaar>(
  VaarNotifier.new,
);

/// Alunos do ensino fundamental com notas, classificados (1492): atualiza
/// sozinho quando muda o cadastro, a frequência ou as notas.
final linhasVaarProvider = Provider<List<LinhaVaar>>((ref) {
  final e = ref.watch(vaarProvider);
  final turmas = {for (final t in ref.watch(turmasRedeProvider)) t.id: t};
  return [
    for (final a in ref.watch(alunosProvider))
      if (turmas[a.turmaId] case final t?)
        if ((t.etapa == Etapa.anosIniciais || t.etapa == Etapa.anosFinais) &&
            a.notasPorDisciplina.isNotEmpty)
          LinhaVaar(
            a,
            t.escolaId,
            serieDaTurma(t.nome),
            grupoRaca(a.corRaca),
            classificar(a, serieDaTurma(t.nome), e),
          ),
  ];
});
