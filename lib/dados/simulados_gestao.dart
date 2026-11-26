import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Avaliação e apuração de simulados (TR do PE 056/2026, itens 1148 a
// 1163): prova com nome e data, gabarito por questão (descritor,
// disciplina, peso), folha de resposta com o nome do aluno (até 45+
// questões), lançamento das respostas por turma (digitação, arquivo da
// leitora ou resposta online pelo aluno, com correção automática),
// resultados por questão com descritor e comparativos entre turmas e
// unidades. Descritores de exemplo no padrão das matrizes do SAEB.

class QuestaoSimulado {
  const QuestaoSimulado(
    this.numero,
    this.gabarito,
    this.descritor,
    this.disciplina, {
    this.peso = 1,
  });
  final int numero;

  /// Alternativa correta (A–E).
  final String gabarito;
  final String descritor;
  final String disciplina;
  final double peso;
}

class Simulado {
  const Simulado({
    required this.id,
    required this.nome,
    required this.data,
    required this.serie,
    required this.questoes,
    this.complementar = '',
  });
  final String id;
  final String nome;
  final DateTime data;
  final String serie;
  final List<QuestaoSimulado> questoes;

  /// Avaliações complementares (1152).
  final String complementar;
}

class EstadoSimulados {
  const EstadoSimulados({this.simulados = const [], this.respostas = const {}});
  final List<Simulado> simulados;

  /// 'simulado|aluno' → respostas (A–E ou espaço).
  final Map<String, String> respostas;

  bool temLancamento(String simuladoId) =>
      respostas.keys.any((k) => k.startsWith('$simuladoId|'));

  EstadoSimulados copiar({
    List<Simulado>? simulados,
    Map<String, String>? respostas,
  }) => EstadoSimulados(
    simulados: simulados ?? this.simulados,
    respostas: respostas ?? this.respostas,
  );
}

/// Pontuação ponderada e percentual de acerto do aluno.
({double pontos, double maximo, double pct}) resultado(
  Simulado s,
  String respostas,
) {
  var p = 0.0, m = 0.0;
  for (final q in s.questoes) {
    m += q.peso;
    if (q.numero - 1 < respostas.length &&
        respostas[q.numero - 1].toUpperCase() == q.gabarito) {
      p += q.peso;
    }
  }
  return (pontos: p, maximo: m, pct: m == 0 ? 0 : p / m * 100);
}

class SimuladosNotifier extends Notifier<EstadoSimulados> {
  @override
  EstadoSimulados build() {
    final h = ref.read(hojeGestaoProvider);
    const desc = [
      'D1 Localizar informações explícitas',
      'D3 Inferir o sentido de palavra',
      'D4 Inferir informação implícita',
      'D6 Identificar o tema',
    ];
    const descMat = [
      'D19 Resolver problema com números naturais',
      'D21 Reconhecer frações',
      'D28 Resolver problema com porcentagem',
      'D15 Medidas de tempo',
    ];
    return EstadoSimulados(
      simulados: [
        Simulado(
          id: 'sm-1',
          nome: 'Simulado diagnóstico — 5º ano',
          data: h.subtract(const Duration(days: 20)),
          serie: '5º ano',
          questoes: [
            for (var i = 1; i <= 45; i++)
              QuestaoSimulado(
                i,
                'ABCDE'[(i * 7) % 5],
                i <= 22 ? desc[i % 4] : descMat[i % 4],
                i <= 22 ? 'Língua Portuguesa' : 'Matemática',
              ),
          ],
        ),
      ],
    );
  }

  String? salvar(Simulado s) {
    if (s.nome.trim().isEmpty) return 'Informe o nome da prova';
    if (s.questoes.isEmpty) return 'Cadastre o gabarito';
    if (s.questoes.any(
      (q) => !'ABCDE'.contains(q.gabarito) || q.gabarito.length != 1,
    )) {
      return 'Gabarito deve ser A, B, C, D ou E';
    }
    final existe = state.simulados.any((x) => x.id == s.id);
    if (existe && state.temLancamento(s.id)) {
      return 'Prova com respostas lançadas não pode ser alterada';
    }
    state = state.copiar(
      simulados: existe
          ? [for (final x in state.simulados) x.id == s.id ? s : x]
          : [...state.simulados, s],
    );
    return null;
  }

  /// Lançamento manual, pela leitora ou online (1150, 1158, 1161, 1162).
  String? lancar(String simuladoId, String alunoId, String respostas) {
    final s = state.simulados.firstWhere((x) => x.id == simuladoId);
    final r = respostas.toUpperCase().replaceAll(RegExp(r'[^A-E ]'), '');
    if (r.length > s.questoes.length) return 'Mais respostas que questões';
    state = state.copiar(
      respostas: {
        ...state.respostas,
        '$simuladoId|$alunoId': r.padRight(s.questoes.length),
      },
    );
    return null;
  }

  /// Importação do arquivo da leitora (linhas "aluno;respostas").
  int importar(String simuladoId, String texto) {
    var n = 0;
    for (final l in texto.split(RegExp(r'\r?\n'))) {
      final c = l.split(RegExp('[;,]'));
      if (c.length >= 2 &&
          lancar(simuladoId, c[0].trim(), c[1].trim()) == null) {
        n++;
      }
    }
    return n;
  }
}

final simuladosProvider = NotifierProvider<SimuladosNotifier, EstadoSimulados>(
  SimuladosNotifier.new,
);
